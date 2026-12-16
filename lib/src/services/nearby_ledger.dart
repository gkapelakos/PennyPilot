import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart'
    show AesGcm, SecretBox, SecretKey;
import '../data/models/transaction_model.dart';
import 'ledger_exchange.dart';

/// One foreground session with a fresh 120-bit secret. The host listens
/// on one private interface only. Each side must prove possession before
/// the other sends a ledger. Roles and both challenges bind every message.
class NearbyLedger {
  ServerSocket? _server;
  Socket? _peer;
  bool _closed = false;
  static const _timeout = Duration(seconds: 45);
  static final _random = Random.secure();
  static List<int> _bytes(int count) =>
      List.generate(count, (_) => _random.nextInt(256));
  static String newCode() => base64Url.encode(_bytes(15));
  static bool privateAddress(InternetAddress address) {
    if (address.type != InternetAddressType.IPv4) return false;
    final b = address.rawAddress;
    return b[0] == 10 ||
        (b[0] == 192 && b[1] == 168) ||
        (b[0] == 172 && b[1] >= 16 && b[1] <= 31);
  }

  static Future<InternetAddress> interface() async {
    final networks =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    return networks
        .expand((network) => network.addresses)
        .firstWhere(privateAddress);
  }

  Future<int> listen(InternetAddress address) async {
    if (!privateAddress(address) && !address.isLoopback) {
      throw const FormatException();
    }
    final server = await ServerSocket.bind(address, 0, backlog: 1);
    if (_closed) {
      await server.close();
      throw StateError('Closed');
    }
    _server = server;
    return server.port;
  }

  void close() {
    _closed = true;
    _peer?.destroy();
    _server?.close();
  }

  Future<List<TransactionModel>> exchange(
      String code, List<Map<String, dynamic>> rows,
      {InternetAddress? address, int? port}) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{20}$').hasMatch(code)) {
      throw const FormatException();
    }
    final host = address == null;
    if (!host && !privateAddress(address) && !address.isLoopback) {
      throw const FormatException();
    }
    try {
      final socket = host
          ? await _server!.first.timeout(const Duration(minutes: 2))
          : await Socket.connect(address, port!,
              timeout: const Duration(seconds: 10));
      _peer = socket;
      if (_closed ||
          (!privateAddress(socket.remoteAddress) &&
              !socket.remoteAddress.isLoopback)) {
        throw StateError('Invalid peer');
      }
      final wire = _Frames(socket);
      final cipher = AesGcm.with256bits();
      final key = SecretKey(
          sha256.convert(utf8.encode('PennyPilot LAN v1:$code')).bytes);
      final nonce = _bytes(24);
      await wire.send(nonce);
      final remote = await wire.read(24);
      if (remote.length != 24) throw const FormatException();
      final session = host ? [...nonce, ...remote] : [...remote, ...nonce];
      Future<void> send(int role, List<int> bytes) async {
        final box = await cipher
            .encrypt(bytes, secretKey: key, aad: [role, ...session]);
        await wire.send(box.concatenation());
      }

      Future<List<int>> receive(int role, int limit) async {
        final bytes = await wire.read(limit);
        return cipher.decrypt(
            SecretBox.fromConcatenation(bytes, nonceLength: 12, macLength: 16),
            secretKey: key,
            aad: [role, ...session]);
      }

      await send(host ? 1 : 2, [1]);
      await receive(host ? 2 : 1, 29);
      final outgoing = utf8.encode(jsonEncode(rows));
      if (outgoing.length > LedgerExchange.maxSize - 28) {
        throw const FormatException();
      }
      final incoming = await Future.wait([
        send(host ? 3 : 4, outgoing).then<List<int>>((_) => []),
        receive(host ? 4 : 3, LedgerExchange.maxSize)
      ], eagerError: true)
          .timeout(_timeout);
      final result = LedgerExchange.decode(incoming.last);
      await send(host ? 5 : 6, [1]);
      await receive(host ? 6 : 5, 29);
      await socket.close();
      return result;
    } finally {
      close();
    }
  }
}

class _Frames {
  final Socket socket;
  late final StreamIterator<Uint8List> stream = StreamIterator(socket);
  Uint8List remaining = Uint8List(0);
  _Frames(this.socket);
  Future<void> send(List<int> data) async {
    socket.add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List());
    socket.add(data);
    await socket.flush().timeout(NearbyLedger._timeout);
  }

  Future<Uint8List> read(int max) async {
    final size = ByteData.sublistView(await _take(4)).getUint32(0);
    if (size < 1 || size > max) throw const FormatException();
    return _take(size).timeout(NearbyLedger._timeout);
  }

  Future<Uint8List> _take(int n) async {
    final result = Uint8List(n);
    var offset = 0;
    while (offset < n) {
      if (remaining.isEmpty) {
        if (!await stream.moveNext().timeout(NearbyLedger._timeout)) {
          throw const FormatException();
        }
        remaining = stream.current;
      }
      final count = min(n - offset, remaining.length);
      result.setRange(offset, offset + count, remaining);
      remaining = Uint8List.sublistView(remaining, count);
      offset += count;
    }
    return result;
  }
}
