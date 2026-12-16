import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../presentation/providers/privacy_provider.dart';
import '../config/google_oauth_config.dart';
import 'mail_sources.dart';
import 'secure_storage_service.dart';

final authServiceProvider =
    AsyncNotifierProvider<AuthService, List<MailAccount>>(AuthService.new);
const outlookClientId = String.fromEnvironment('OUTLOOK_CLIENT_ID');
const _redirect = 'com.example.pennypilot:/oauthredirect';
const _microsoft = AuthorizationServiceConfiguration(
    authorizationEndpoint:
        'https://login.microsoftonline.com/common/oauth2/v2.0/authorize',
    tokenEndpoint:
        'https://login.microsoftonline.com/common/oauth2/v2.0/token');
const _scopes = [
  'offline_access',
  'https://graph.microsoft.com/User.Read',
  'https://graph.microsoft.com/Mail.Read'
];

class AuthService extends AsyncNotifier<List<MailAccount>> {
  AuthService({GoogleSignIn? google, this.clientFactory, this.imapFactory})
      : _google = google ??
            GoogleSignIn(scopes: GoogleOAuthConfig.gmailReadOnlyScopes);
  final GoogleSignIn _google;
  final http.Client Function()? clientFactory;
  final ImapMailbox Function(MailProvider)? imapFactory;
  ImapMailbox _mailbox(MailProvider p) =>
      imapFactory?.call(p) ?? ImapMailbox(p);
  String _client = outlookClientId;
  static bool validClient(String id) =>
      RegExp(r'^[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}$',
              caseSensitive: false)
          .hasMatch(id);
  final _appAuth = const FlutterAppAuth();
  SecureStorageService get _storage =>
      ref.read(secureStorageServiceProvider.notifier);
  String _key(MailProvider provider) => 'mail.v1.${provider.name}';
  static const _reconnect =
      MailFailure('Sign in again to restore mail access.');

  @override
  Future<List<MailAccount>> build() async {
    final result = <MailAccount>[];
    for (final provider in MailProvider.values) {
      final record = await _storage.readJson(_key(provider));
      if (record != null) {
        if (provider == MailProvider.outlook) {
          _client = record['client'] as String? ?? outlookClientId;
        }
        result.add(MailAccount(provider, record['address'],
            DateTime.tryParse(record['sync'] ?? '')));
      }
    }
    return result;
  }

  Future<List<MailAccount>> accounts() => future;
  void _checkOnline() {
    if (ref.read(privacyServiceProvider).isLocalOnlyMode) {
      throw const MailFailure('Email is paused in local-only mode.');
    }
  }

  Future<void> _save(MailAccount account, {String? secret}) async {
    _checkOnline();
    final list = await future;
    await _storage.writeJson(_key(account.provider), {
      if (account.provider == MailProvider.outlook) 'client': _client,
      'address': account.address,
      'sync': account.lastSync?.toIso8601String(),
      if (secret != null) 'secret': secret,
    });
    state = AsyncData(
        [...list.where((item) => item.provider != account.provider), account]);
  }

  Future<String?> _secret(MailAccount account) async {
    final record = await _storage.readJson(_key(account.provider));
    if (record?['address'] != account.address) throw _reconnect;
    return record?['secret'] as String?;
  }

  Future<void> synced(MailAccount account) async {
    final secret = await _secret(account);
    await _save(MailAccount(account.provider, account.address, DateTime.now()),
        secret: secret);
  }

  MailApi _gmail(GoogleSignInAccount user) {
    String? access;
    return MailApi(MailProvider.gmail, (refresh) async {
      _checkOnline();
      if (refresh) {
        await user.clearAuthCache();
        access = null;
      }
      access ??= (await user.authentication).accessToken;
      if (access == null || access!.isEmpty) throw _reconnect;
      return access!;
    }, client: clientFactory?.call());
  }

  Stream<ReceiptMail> _imapMessages(
      MailAccount account, String password, String? sender) async* {
    final mailbox = _mailbox(account.provider);
    try {
      final inbox = await mailbox.open(account.address, password);
      yield* mailbox.messages(inbox, sender: sender);
    } finally {
      await mailbox.close();
    }
  }

  Future<bool> connect(MailProvider provider,
      {String email = '',
      String password = '',
      String clientId = outlookClientId}) async {
    _checkOnline();
    final previous =
        (await future).where((a) => a.provider == provider).firstOrNull;
    try {
      if (provider == MailProvider.icloud ||
          provider == MailProvider.gmail &&
              (email.isNotEmpty || password.isNotEmpty)) {
        final address = email.trim().toLowerCase();
        final secret = password.replaceAll(RegExp(r'\s+'), '');
        final mailbox = _mailbox(provider);
        try {
          await mailbox.open(address, secret);
          await _save(
              MailAccount(provider, address,
                  previous?.address == address ? previous?.lastSync : null),
              secret: secret);
        } finally {
          await mailbox.close();
        }
        return true;
      }
      switch (provider) {
        case MailProvider.gmail:
          // Failed profile checks can leave the SDK signed in. Explicit retries
          // must reopen the account picker rather than reusing a stale user.
          if (_google.currentUser != null) await _google.signOut();
          final user = await _google.signIn();
          if (user == null) return false;
          final api = _gmail(user);
          try {
            String address;
            try {
              address = await api.profile();
              await api.checkGmail();
            } on GmailConsentRequired {
              if (!await _google
                  .requestScopes(GoogleOAuthConfig.gmailReadOnlyScopes)) {
                throw const MailFailure('Gmail read access was declined.');
              }
              await user.clearAuthCache();
              final retry = _gmail(user);
              try {
                address = await retry.profile();
                await retry.checkGmail();
              } finally {
                retry.close();
              }
            }
            if (address.toLowerCase() != user.email.toLowerCase()) {
              throw _reconnect;
            }
            await _save(MailAccount(provider, user.email,
                previous?.address == user.email ? previous?.lastSync : null));
          } finally {
            api.close();
          }
        case MailProvider.outlook:
          if (!validClient(clientId)) {
            throw const MailFailure(
                'Enter the Microsoft application (client) ID.');
          }
          final response = await _appAuth.authorizeAndExchangeCode(
              AuthorizationTokenRequest(clientId, _redirect,
                  serviceConfiguration: _microsoft,
                  scopes: _scopes,
                  promptValues: ['select_account']));
          final api = MailApi(provider,
              (_) async => response.accessToken ?? (throw _reconnect));
          try {
            final address = await api.profile();
            _client = clientId;
            await _save(MailAccount(provider, address),
                secret: response.refreshToken ?? (throw _reconnect));
          } finally {
            api.close();
          }
        case MailProvider.icloud:
          throw _reconnect;
      }
      return true;
    } on FlutterAppAuthUserCancelledException {
      return false;
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled') return false;
      if (provider == MailProvider.gmail &&
          (e.message?.contains('10:') == true ||
              e.message?.contains('12500:') == true)) {
        throw const MailFailure(
            'Google could not authorize this build. Try a Google app password if your account supports it.');
      }
      throw MailFailure(
          '${provider.label} sign-in failed. Check your connection and account permissions.');
    }
  }

  Stream<ReceiptMail> messages(MailAccount account, {String? sender}) async* {
    _checkOnline();
    final secret = await _secret(account);
    switch (account.provider) {
      case MailProvider.gmail:
        if (secret != null) {
          yield* _imapMessages(account, secret, sender);
          return;
        }
        final user = _google.currentUser ?? await _google.signInSilently();
        if (user == null || user.email != account.address) throw _reconnect;
        final api = _gmail(user);
        try {
          yield* api.gmail(sender: sender);
        } finally {
          api.close();
        }
      case MailProvider.outlook:
        if (!validClient(_client)) {
          throw const MailFailure('Outlook is unavailable in this build.');
        }
        String? access;
        var refreshToken = secret ?? (throw _reconnect);
        final api = MailApi(account.provider, (refresh) async {
          _checkOnline();
          if (access == null || refresh) {
            final result = await _appAuth.token(TokenRequest(_client, _redirect,
                serviceConfiguration: _microsoft,
                refreshToken: refreshToken,
                scopes: _scopes));
            access = result.accessToken ?? (throw _reconnect);
            if (result.refreshToken != null) {
              refreshToken = result.refreshToken!;
              await _secret(account);
              await _save(account, secret: refreshToken);
            }
          }
          return access!;
        });
        try {
          yield* api.outlook(sender: sender);
        } finally {
          api.close();
        }
      case MailProvider.icloud:
        yield* _imapMessages(account, secret ?? (throw _reconnect), sender);
    }
  }

  Future<void> disconnect(MailProvider provider) async {
    final list = await future;
    await _storage.delete(_key(provider));
    state = AsyncData(list.where((item) => item.provider != provider).toList());
    if (provider == MailProvider.gmail && _google.currentUser != null) {
      await _google.signOut();
    }
  }

  Future<void> signOut() async {
    for (final provider in MailProvider.values) {
      await _storage.delete(_key(provider));
    }
    state = const AsyncData([]);
    try {
      await _google.signOut();
    } on PlatformException {
      // Local credentials are gone even when Google Play Services is offline.
    }
  }
}
