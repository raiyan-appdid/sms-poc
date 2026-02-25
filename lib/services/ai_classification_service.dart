import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/raw_sms.dart';
import '../models/transaction.dart';

class AiClassificationService {
  static const String _apiKeyPref = 'gemini_api_key';
  static const int _batchSize = 30; // Messages per API call

  /// Get stored API key.
  static Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiKeyPref);
  }

  /// Save API key.
  static Future<void> setApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyPref, key);
  }

  /// Check if API key is configured.
  static Future<bool> hasApiKey() async {
    final key = await getApiKey();
    return key != null && key.trim().isNotEmpty;
  }

  /// Classify a list of raw SMS messages using Gemini AI.
  /// Returns a list of Transactions (only actual credit/debit, no spam/offers).
  static Future<List<Transaction>> classifyMessages(List<RawSms> messages, {void Function(int processed, int total)? onProgress}) async {
    final apiKey = await getApiKey();
    if (apiKey == null || apiKey.trim().isEmpty) {
      throw Exception('Gemini API key not set. Go to Settings to add it.');
    }

    final model = GenerativeModel(model: 'gemini-2.0-flash', apiKey: apiKey);

    final allTransactions = <Transaction>[];

    // Process in batches
    for (int i = 0; i < messages.length; i += _batchSize) {
      final end = (i + _batchSize > messages.length) ? messages.length : i + _batchSize;
      final batch = messages.sublist(i, end);

      final batchResult = await _classifyBatch(model, batch);
      allTransactions.addAll(batchResult);

      onProgress?.call(end, messages.length);
    }

    // Sort by date descending
    allTransactions.sort((a, b) => b.date.compareTo(a.date));
    return allTransactions;
  }

  static Future<List<Transaction>> _classifyBatch(GenerativeModel model, List<RawSms> batch) async {
    // Build the prompt with numbered messages
    final buffer = StringBuffer();
    buffer.writeln(
      'You are a financial SMS classifier. Analyze the following SMS messages and identify ONLY real bank/UPI/wallet transaction messages. '
      'Ignore loan offers, promotional messages, OTPs, balance inquiries with no transaction, advertisements, '
      'credit card offers, insurance offers, and any message that is NOT an actual money movement (credit or debit).',
    );
    buffer.writeln();
    buffer.writeln('For each REAL transaction, output a JSON object with these fields:');
    buffer.writeln('- "index": the message number (0-based)');
    buffer.writeln('- "type": "credit" or "debit"');
    buffer.writeln('- "amount": the transaction amount as a number (no commas, no currency symbol)');
    buffer.writeln();
    buffer.writeln('Return ONLY a JSON array of matching transactions. If no messages are transactions, return an empty array [].');
    buffer.writeln('Do NOT include any explanation or markdown, just raw JSON.');
    buffer.writeln();
    buffer.writeln('Messages:');

    for (int i = 0; i < batch.length; i++) {
      buffer.writeln('[$i] From: ${batch[i].sender}');
      buffer.writeln('    Body: ${batch[i].body}');
      buffer.writeln();
    }

    try {
      final response = await model.generateContent([Content.text(buffer.toString())]);
      final text = response.text;
      if (text == null || text.trim().isEmpty) return [];

      // Extract JSON from response (handle possible markdown code blocks)
      String jsonStr = text.trim();
      if (jsonStr.startsWith('```')) {
        jsonStr = jsonStr.replaceAll(RegExp(r'^```(?:json)?\s*'), '');
        jsonStr = jsonStr.replaceAll(RegExp(r'\s*```$'), '');
      }

      final List<dynamic> parsed = jsonDecode(jsonStr);
      final transactions = <Transaction>[];

      for (final item in parsed) {
        final index = item['index'] as int?;
        final typeStr = item['type'] as String?;
        final amount = (item['amount'] is num) ? (item['amount'] as num).toDouble() : double.tryParse(item['amount']?.toString() ?? '');

        if (index == null || index < 0 || index >= batch.length) continue;
        if (typeStr == null) continue;
        if (amount == null || amount <= 0) continue;

        final type = typeStr.toLowerCase() == 'credit' ? TransactionType.credit : TransactionType.debit;

        transactions.add(Transaction(type: type, amount: amount, date: batch[index].date, sender: batch[index].sender, body: batch[index].body));
      }

      return transactions;
    } catch (e) {
      // If a single batch fails, log and return empty rather than crashing
      // ignore: avoid_print
      print('AI classification error for batch: $e');
      return [];
    }
  }
}
