import 'package:another_telephony/telephony.dart';
import '../models/raw_sms.dart';
import '../models/transaction.dart';
import 'ai_classification_service.dart';

/// Result containing both parsed transactions and all raw messages.
class SmsResult {
  final List<Transaction> transactions;
  final List<RawSms> allMessages;
  final bool usedAi;

  SmsResult({required this.transactions, required this.allMessages, this.usedAi = false});
}

class SmsService {
  final Telephony _telephony = Telephony.instance;

  /// Fetches all SMS messages, returns both parsed transactions and full raw list.
  /// If a Gemini API key is set, uses AI for accurate classification.
  /// Otherwise falls back to keyword-based parsing.
  Future<SmsResult> fetchAll({void Function(String status)? onStatus, void Function(int processed, int total)? onAiProgress}) async {
    onStatus?.call('Requesting permissions...');
    final bool? permGranted = await _telephony.requestPhoneAndSmsPermissions;
    if (permGranted == null || !permGranted) {
      return SmsResult(transactions: [], allMessages: []);
    }

    onStatus?.call('Reading SMS inbox...');
    final List<SmsMessage> messages = await _telephony.getInboxSms(columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE]);

    // Build raw messages list
    final List<RawSms> allMessages = [];
    for (final msg in messages) {
      final date = msg.date != null ? DateTime.fromMillisecondsSinceEpoch(msg.date!) : DateTime.now();
      allMessages.add(RawSms(sender: msg.address ?? 'Unknown', body: msg.body ?? '', date: date));
    }
    allMessages.sort((a, b) => b.date.compareTo(a.date));

    // Check if AI is available
    final hasAi = await AiClassificationService.hasApiKey();
    List<Transaction> transactions;
    bool usedAi = false;

    if (hasAi) {
      onStatus?.call('Classifying with AI (${allMessages.length} messages)...');
      try {
        transactions = await AiClassificationService.classifyMessages(allMessages, onProgress: onAiProgress);
        usedAi = true;
      } catch (e) {
        // Fallback to keyword parsing if AI fails
        onStatus?.call('AI failed, using keyword fallback...');
        transactions = _keywordParse(messages);
      }
    } else {
      onStatus?.call('Parsing transactions (no AI key set)...');
      transactions = _keywordParse(messages);
    }

    return SmsResult(transactions: transactions, allMessages: allMessages, usedAi: usedAi);
  }

  /// Fallback: keyword-based parsing (original logic).
  List<Transaction> _keywordParse(List<SmsMessage> messages) {
    final List<Transaction> transactions = [];
    for (final msg in messages) {
      final parsed = _parseMessage(msg);
      if (parsed != null) {
        transactions.add(parsed);
      }
    }
    transactions.sort((a, b) => b.date.compareTo(a.date));
    return transactions;
  }

  /// Attempts to parse a single SMS into a Transaction.
  /// Returns null if the message is not a recognizable transaction SMS.
  Transaction? _parseMessage(SmsMessage msg) {
    final body = msg.body;
    if (body == null || body.isEmpty) return null;

    final lowerBody = body.toLowerCase();

    // Determine transaction type
    TransactionType? type;
    if (_isCredited(lowerBody)) {
      type = TransactionType.credit;
    } else if (_isDebited(lowerBody)) {
      type = TransactionType.debit;
    }

    if (type == null) return null;

    // Extract amount
    final amount = _extractAmount(body);
    if (amount == null || amount <= 0) return null;

    // Parse date
    final date = msg.date != null ? DateTime.fromMillisecondsSinceEpoch(msg.date!) : DateTime.now();

    return Transaction(type: type, amount: amount, date: date, sender: msg.address ?? 'Unknown', body: body);
  }

  bool _isCredited(String lowerBody) {
    return lowerBody.contains('credited') || lowerBody.contains('received') || lowerBody.contains('deposited') || lowerBody.contains('credit') && lowerBody.contains('inr') || lowerBody.contains('credit') && lowerBody.contains('rs') || RegExp(r'\bcr\b').hasMatch(lowerBody);
  }

  bool _isDebited(String lowerBody) {
    return lowerBody.contains('debited') || lowerBody.contains('withdrawn') || lowerBody.contains('spent') || lowerBody.contains('paid') || lowerBody.contains('purchase') || lowerBody.contains('debit') && lowerBody.contains('inr') || lowerBody.contains('debit') && lowerBody.contains('rs') || RegExp(r'\bdr\b').hasMatch(lowerBody);
  }

  /// Extracts the monetary amount from the SMS body.
  /// Looks for patterns like Rs.1000, Rs 1,000.50, INR 500, ₹2000 etc.
  double? _extractAmount(String body) {
    // Common patterns for amounts in Indian bank SMS
    final patterns = [RegExp(r'(?:rs\.?|inr\.?|₹)\s*([\d,]+\.?\d*)', caseSensitive: false), RegExp(r'([\d,]+\.?\d*)\s*(?:rs\.?|inr|₹)', caseSensitive: false), RegExp(r'(?:amount|amt)[\s:]*(?:rs\.?|inr\.?|₹)?\s*([\d,]+\.?\d*)', caseSensitive: false)];

    for (final pattern in patterns) {
      final match = pattern.firstMatch(body);
      if (match != null) {
        final amountStr = match.group(1)?.replaceAll(',', '');
        if (amountStr != null) {
          final amount = double.tryParse(amountStr);
          if (amount != null && amount > 0) {
            return amount;
          }
        }
      }
    }
    return null;
  }
}
