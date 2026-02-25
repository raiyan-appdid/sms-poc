import 'package:flutter/material.dart';
import '../services/ai_classification_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _controller = TextEditingController();
  bool _obscure = true;
  bool _isSaving = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadKey();
  }

  Future<void> _loadKey() async {
    final key = await AiClassificationService.getApiKey();
    if (key != null) {
      _controller.text = key;
    }
    setState(() => _loaded = true);
  }

  Future<void> _saveKey() async {
    final key = _controller.text.trim();
    if (key.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter an API key')));
      return;
    }

    setState(() => _isSaving = true);
    await AiClassificationService.setApiKey(key);
    setState(() => _isSaving = false);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('API key saved! Go back and refresh to use AI classification.'), backgroundColor: Colors.green));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings'), backgroundColor: Theme.of(context).colorScheme.inversePrimary),
      body:
          !_loaded
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Info card
                    Card(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 8), Text('AI-Powered Classification', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))]),
                            const SizedBox(height: 8),
                            const Text(
                              'This app uses Google Gemini Flash to accurately classify your '
                              'SMS messages as real credit/debit transactions. It filters out '
                              'loan offers, promotions, OTPs, and other non-transaction messages.',
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Gemini Flash is extremely cheap — free tier gives 15 requests/minute. '
                              'Paid usage costs ~\$0.075 per million tokens.',
                              style: TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    Text('Gemini API Key', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    const Text('Get your free API key from Google AI Studio:\nhttps://aistudio.google.com/apikey', style: TextStyle(fontSize: 13, color: Colors.grey)),
                    const SizedBox(height: 12),

                    TextField(controller: _controller, obscureText: _obscure, decoration: InputDecoration(border: const OutlineInputBorder(), hintText: 'Paste your Gemini API key here', prefixIcon: const Icon(Icons.key), suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _obscure = !_obscure)))),

                    const SizedBox(height: 20),

                    SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _isSaving ? null : _saveKey, icon: _isSaving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save), label: Text(_isSaving ? 'Saving...' : 'Save API Key'))),

                    const SizedBox(height: 32),

                    // How it works
                    Text('How it works', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    const _StepTile(step: '1', text: 'App reads all SMS from your phone inbox'),
                    const _StepTile(step: '2', text: 'Messages are sent in batches to Gemini AI for classification'),
                    const _StepTile(step: '3', text: 'AI identifies real transactions, ignoring spam/offers/OTPs'),
                    const _StepTile(step: '4', text: 'Accurate credit & debit totals are shown per month'),
                  ],
                ),
              ),
    );
  }
}

class _StepTile extends StatelessWidget {
  final String step;
  final String text;

  const _StepTile({required this.step, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [CircleAvatar(radius: 12, child: Text(step, style: const TextStyle(fontSize: 12))), const SizedBox(width: 12), Expanded(child: Text(text))]));
  }
}
