enum TransactionType { credit, debit }

class Transaction {
  final TransactionType type;
  final double amount;
  final DateTime date;
  final String sender;
  final String body;

  Transaction({required this.type, required this.amount, required this.date, required this.sender, required this.body});
}
