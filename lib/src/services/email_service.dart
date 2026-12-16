import 'package:flutter/services.dart';
import 'package:isar_community/isar.dart';
import '../data/models/email_sender_preference_model.dart';
import '../data/models/receipt_line_item_model.dart';
import '../data/models/transaction_model.dart';
import 'auth_service.dart';
import 'categorization_service.dart';
import 'mail_sources.dart';
import 'privacy_service.dart';
import 'receipt_extraction_service.dart';
import 'subscription_intelligence_service.dart';

class EmailService {
  final AuthService _auth;
  final ReceiptExtractionService _receipts;
  final SubscriptionIntelligenceService _subscriptions;
  final CategorizationService _categories;
  final PrivacyService _privacy;
  final Isar _isar;
  final String currency;
  bool _busy = false;

  EmailService(this._auth, this._receipts, this._subscriptions,
      this._categories, this._privacy, this._isar,
      {this.currency = 'USD'});

  Future<int> scanEmails({MailAccount? account, String? sender}) async {
    final results = await _scan(account: account, sender: sender);
    return results.length;
  }

  Future<List<TransactionModel>> previewScan({int limit = 5}) =>
      _scan(limit: limit);

  static final _address = RegExp(r'^[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}$');
  Future<List<TransactionModel>> _scan(
      {MailAccount? account, String? sender, int? limit}) async {
    if (_privacy.isLocalOnlyMode) return [];
    if (_busy) throw const MailFailure('A mail scan is already running.');
    if (sender != null && !_address.hasMatch(sender)) {
      throw const MailFailure('Invalid sender address.');
    }
    _busy = true;
    try {
      final results = <TransactionModel>[];
      final errors = <String>[];
      final accounts = account == null ? await _auth.accounts() : [account];
      for (final inbox in accounts) {
        try {
          await for (final message in _auth.messages(inbox, sender: sender)) {
            if (_privacy.isLocalOnlyMode) {
              throw const MailFailure('Email is paused in local-only mode.');
            }
            final address =
                (RegExp(r'<([^<>]+)>').firstMatch(message.sender)?.group(1) ??
                        message.sender)
                    .trim()
                    .toLowerCase();
            if (!_address.hasMatch(address) ||
                sender != null && address != sender) {
              continue;
            }
            final tx =
                await _process(inbox, message, address, preview: limit != null);
            if (tx != null) results.add(tx);
            if (limit != null && results.length >= limit) return results;
          }
          if (limit == null && sender == null) await _auth.synced(inbox);
        } catch (e) {
          errors.add('${inbox.provider.label} · ${mailError(e)}');
          if (_privacy.isLocalOnlyMode) break;
        }
      }
      if (limit == null && results.isNotEmpty) {
        await _subscriptions.detectSubscriptions();
      }
      if (errors.isNotEmpty) {
        throw MailFailure([
          if (limit == null && results.isNotEmpty)
            'Imported ${results.length}.',
          ...errors
        ].join('\n'));
      }
      return results;
    } finally {
      _busy = false;
    }
  }

  Future<EmailSenderPreferenceModel?> _preference(String email) =>
      _isar.emailSenderPreferenceModels
          .filter()
          .senderEmailEqualTo(email, caseSensitive: false)
          .findFirst();

  Future<bool> _exists(String id, String? legacy, String? previous) async {
    final rows = _isar.transactionModels;
    if (await rows.filter().originalEmailIdEqualTo(id).findFirst() != null) {
      return true;
    }
    if (previous != null &&
        await rows.filter().originalEmailIdEqualTo(previous).findFirst() !=
            null) {
      return true;
    }
    return legacy != null &&
        await rows.filter().originalEmailIdEqualTo(legacy).findFirst() != null;
  }

  Future<TransactionModel?> _process(
      MailAccount account, ReceiptMail message, String address,
      {required bool preview}) async {
    final id =
        '${account.key}:${account.provider == MailProvider.gmail ? message.stableId : message.id}';
    final legacy = account.provider == MailProvider.gmail ? message.id : null;
    final previous = legacy != null && legacy != message.stableId
        ? '${account.key}:$legacy'
        : null;
    if (await _exists(id, legacy, previous) ||
        (await _preference(address))?.scanEnabled == false) {
      return null;
    }
    var body = message.body;
    if (message.pdf != null && !RegExp(r'\d[.,]\d{2}').hasMatch(body)) {
      try {
        final text = await const MethodChannel('pennypilot/home')
            .invokeMethod<String>('pdf', message.pdf);
        if (text != null && text.trim().isNotEmpty) body = text;
      } on PlatformException {
        // Keep the text receipt when the attachment cannot be opened.
      } on MissingPluginException {
        // Only Android provides the PDF renderer.
      }
    }
    final data = await _receipts.extractReceiptData(
        emailBody: body,
        emailSubject: message.subject,
        emailSender: message.sender,
        emailId: id,
        preview: preview);
    TransactionModel? transaction;
    if (data.totalAmount > 0 && data.totalAmount.isFinite) {
      transaction = TransactionModel()
        ..merchantName = data.merchantName
        ..rawMerchantName = data.rawMerchantName
        ..amount = data.totalAmount
        ..currency = data.currency ?? currency
        ..subtotalAmount = data.subtotalAmount
        ..taxAmount = data.taxAmount
        ..discountAmount = data.discountAmount
        ..tipAmount = data.tipAmount
        ..date = data.dateConfidence == ConfidenceLevel.low
            ? message.date
            : data.date
        ..origin = TransactionOrigin.emailDetected
        ..extractionConfidence = data.overallConfidence
        ..hasLineItems = data.hasLineItems
        ..originalEmailId = id
        ..createdAt = DateTime.now()
        ..categoryId = await _categories.categorizeMerchant(data.merchantName);
    }
    if (preview) return transaction;
    return _isar.writeTxn(() async {
      if (await _exists(id, legacy, previous) || _privacy.isLocalOnlyMode) {
        return null;
      }
      final pref = await _preference(address) ??
          EmailSenderPreferenceModel(
              senderEmail: address,
              senderDomain: address.split('@').last,
              createdAt: DateTime.now());
      if (!pref.scanEnabled) return null;
      pref.lastScannedDate = DateTime.now();
      pref.totalEmailsProcessed++;
      if (transaction != null) {
        pref.totalTransactionsExtracted++;
        pref.isRecognizedMerchant = true;
        final row = await _isar.transactionModels.put(transaction);
        await _isar.receiptLineItemModels.putAll([
          for (final item in data.lineItems)
            ReceiptLineItemModel()
              ..description = item.description
              ..amount = item.amount
              ..type = item.type
              ..order = item.order
              ..transactionId = row
              ..createdAt = DateTime.now()
        ]);
      }
      await _isar.emailSenderPreferenceModels.put(pref);
      return transaction;
    });
  }
}
