import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'models/raw_sms.dart';
import 'models/transaction.dart';
import 'screens/settings_screen.dart';
import 'services/sms_service.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(title: 'Message Fetch', debugShowCheckedModeBanner: false, theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal), useMaterial3: true), home: const TransactionScreen());
  }
}

class TransactionScreen extends StatefulWidget {
  const TransactionScreen({super.key});

  @override
  State<TransactionScreen> createState() => _TransactionScreenState();
}

class _TransactionScreenState extends State<TransactionScreen> with SingleTickerProviderStateMixin {
  final SmsService _smsService = SmsService();
  List<Transaction> _allTransactions = [];
  List<RawSms> _allMessages = [];
  bool _isLoading = true;
  String? _error;
  String _loadingStatus = 'Loading...';
  int _aiProcessed = 0;
  int _aiTotal = 0;
  bool _usedAi = false;

  late TabController _tabController;

  // Currently selected month
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _loadingStatus = 'Loading...';
      _aiProcessed = 0;
      _aiTotal = 0;
    });

    try {
      final result = await _smsService.fetchAll(
        onStatus: (status) {
          if (mounted) setState(() => _loadingStatus = status);
        },
        onAiProgress: (processed, total) {
          if (mounted) {
            setState(() {
              _aiProcessed = processed;
              _aiTotal = total;
            });
          }
        },
      );
      setState(() {
        _allTransactions = result.transactions;
        _allMessages = result.allMessages;
        _usedAi = result.usedAi;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  List<Transaction> get _filteredTransactions {
    return _allTransactions.where((t) {
      return t.date.year == _selectedMonth.year && t.date.month == _selectedMonth.month;
    }).toList();
  }

  double get _totalCredit {
    return _filteredTransactions.where((t) => t.type == TransactionType.credit).fold(0.0, (sum, t) => sum + t.amount);
  }

  double get _totalDebit {
    return _filteredTransactions.where((t) => t.type == TransactionType.debit).fold(0.0, (sum, t) => sum + t.amount);
  }

  /// Returns a list of months that have transactions, plus the current month.
  List<DateTime> get _availableMonths {
    final months = <String, DateTime>{};
    // Always include current month
    final now = DateTime.now();
    months['${now.year}-${now.month}'] = DateTime(now.year, now.month);

    for (final t in _allTransactions) {
      final key = '${t.date.year}-${t.date.month}';
      months[key] = DateTime(t.date.year, t.date.month);
    }

    final sorted = months.values.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  void _previousMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
    });
  }

  List<RawSms> get _filteredMessages {
    return _allMessages.where((m) {
      return m.date.year == _selectedMonth.year && m.date.month == _selectedMonth.month;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final monthFormat = DateFormat('MMMM yyyy');
    final amountFormat = NumberFormat.currency(locale: 'en_IN', symbol: '₹');

    return Scaffold(
      appBar: AppBar(title: const Text('My Transactions'), centerTitle: true, backgroundColor: Theme.of(context).colorScheme.inversePrimary, actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _loadData), IconButton(icon: const Icon(Icons.settings), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())))], bottom: TabBar(controller: _tabController, tabs: const [Tab(icon: Icon(Icons.receipt_long), text: 'Transactions'), Tab(icon: Icon(Icons.message), text: 'All Messages')])),
      body:
          _isLoading
              ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(_loadingStatus, style: Theme.of(context).textTheme.bodyMedium),
                    if (_aiTotal > 0) ...[const SizedBox(height: 8), Padding(padding: const EdgeInsets.symmetric(horizontal: 48), child: LinearProgressIndicator(value: _aiProcessed / _aiTotal)), const SizedBox(height: 4), Text('$_aiProcessed / $_aiTotal messages', style: Theme.of(context).textTheme.bodySmall)],
                  ],
                ),
              )
              : _error != null
              ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.error_outline, size: 48, color: Colors.red), const SizedBox(height: 16), Text('Error: $_error', textAlign: TextAlign.center), const SizedBox(height: 16), ElevatedButton(onPressed: _loadData, child: const Text('Retry'))]))
              : Column(
                children: [
                  // Month Selector
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(icon: const Icon(Icons.chevron_left), onPressed: _previousMonth),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showDatePicker(context: context, initialDate: _selectedMonth, firstDate: DateTime(2015), lastDate: DateTime.now(), initialDatePickerMode: DatePickerMode.year);
                            if (picked != null) {
                              setState(() {
                                _selectedMonth = DateTime(picked.year, picked.month);
                              });
                            }
                          },
                          child: Text(monthFormat.format(_selectedMonth), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                        ),
                        IconButton(icon: const Icon(Icons.chevron_right), onPressed: _nextMonth),
                      ],
                    ),
                  ),

                  // Tabbed content
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        // Tab 1: Transactions
                        _buildTransactionsTab(amountFormat),
                        // Tab 2: All Messages
                        _buildAllMessagesTab(),
                      ],
                    ),
                  ),
                ],
              ),
    );
  }

  Widget _buildTransactionsTab(NumberFormat amountFormat) {
    return Column(
      children: [
        // AI status badge
        if (_usedAi) Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), color: Colors.green.shade50, child: Row(children: [Icon(Icons.auto_awesome, size: 16, color: Colors.green.shade700), const SizedBox(width: 6), Text('Classified by Gemini AI', style: TextStyle(fontSize: 12, color: Colors.green.shade700, fontWeight: FontWeight.w500))])) else Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), color: Colors.orange.shade50, child: Row(children: [Icon(Icons.info_outline, size: 16, color: Colors.orange.shade700), const SizedBox(width: 6), Expanded(child: Text('Using keyword matching (set API key in Settings for AI accuracy)', style: TextStyle(fontSize: 12, color: Colors.orange.shade700)))])),

        // Credit / Debit Summary Cards
        Padding(padding: const EdgeInsets.all(16), child: Row(children: [Expanded(child: _SummaryCard(title: 'Credit', amount: amountFormat.format(_totalCredit), color: Colors.green, icon: Icons.arrow_downward, count: _filteredTransactions.where((t) => t.type == TransactionType.credit).length)), const SizedBox(width: 16), Expanded(child: _SummaryCard(title: 'Debit', amount: amountFormat.format(_totalDebit), color: Colors.red, icon: Icons.arrow_upward, count: _filteredTransactions.where((t) => t.type == TransactionType.debit).length))])),

        // Net balance
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Container(width: double.infinity, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)), child: Text('Net: ${amountFormat.format(_totalCredit - _totalDebit)}', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)))),

        const SizedBox(height: 8),

        // Transaction count
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Align(alignment: Alignment.centerLeft, child: Text('${_filteredTransactions.length} transactions', style: Theme.of(context).textTheme.bodySmall))),

        const SizedBox(height: 4),

        // Transaction List
        Expanded(
          child:
              _filteredTransactions.isEmpty
                  ? const Center(child: Text('No transactions this month'))
                  : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _filteredTransactions.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final txn = _filteredTransactions[index];
                      return _TransactionTile(transaction: txn, amountFormat: amountFormat);
                    },
                  ),
        ),
      ],
    );
  }

  Widget _buildAllMessagesTab() {
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');
    final filtered = _filteredMessages;

    return Column(
      children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Align(alignment: Alignment.centerLeft, child: Text('${filtered.length} messages (${_allMessages.length} total)', style: Theme.of(context).textTheme.bodySmall))),
        Expanded(
          child:
              filtered.isEmpty
                  ? const Center(child: Text('No messages this month'))
                  : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filtered.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final msg = filtered[index];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        leading: CircleAvatar(backgroundColor: Theme.of(context).colorScheme.primaryContainer, child: Icon(Icons.sms, color: Theme.of(context).colorScheme.primary)),
                        title: Text(msg.sender, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(msg.body, maxLines: 2, overflow: TextOverflow.ellipsis), const SizedBox(height: 2), Text(dateFormat.format(msg.date), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey))]),
                        isThreeLine: true,
                        onTap: () {
                          showDialog(context: context, builder: (_) => AlertDialog(title: Text(msg.sender), content: SingleChildScrollView(child: Text(msg.body)), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))]));
                        },
                      );
                    },
                  ),
        ),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String amount;
  final Color color;
  final IconData icon;
  final int count;

  const _SummaryCard({required this.title, required this.amount, required this.color, required this.icon, required this.count});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [Icon(icon, color: color, size: 20), const SizedBox(width: 8), Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w600))]),
            const SizedBox(height: 8),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(amount, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold))),
            const SizedBox(height: 4),
            Text('$count transactions', style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final Transaction transaction;
  final NumberFormat amountFormat;

  const _TransactionTile({required this.transaction, required this.amountFormat});

  @override
  Widget build(BuildContext context) {
    final isCredit = transaction.type == TransactionType.credit;
    final color = isCredit ? Colors.green : Colors.red;
    final prefix = isCredit ? '+' : '-';
    final dateFormat = DateFormat('dd MMM, hh:mm a');

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: CircleAvatar(backgroundColor: color.withOpacity(0.1), child: Icon(isCredit ? Icons.arrow_downward : Icons.arrow_upward, color: color)),
      title: Text(transaction.sender, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(dateFormat.format(transaction.date), style: Theme.of(context).textTheme.bodySmall),
      trailing: Text('$prefix${amountFormat.format(transaction.amount)}', style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 15)),
      onTap: () {
        // Show full SMS body in a dialog
        showDialog(context: context, builder: (_) => AlertDialog(title: Text(transaction.sender), content: Text(transaction.body), actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))]));
      },
    );
  }
}
