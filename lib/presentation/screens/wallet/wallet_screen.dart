import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../data/models/finance_models.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/wallet_provider.dart';

class WalletScreen extends StatefulWidget {
  final bool embedded;
  const WalletScreen({super.key, this.embedded = false});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    context.read<WalletProvider>().load(context.read<AuthProvider>().currentPlayer!.id);
  }

  Future<void> _showAmountDialog({
    required String title,
    required Future<bool> Function(double amount) onConfirm,
  }) async {
    final controller = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\$ ', labelText: 'Amount'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(double.tryParse(controller.text)),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (amount == null || amount <= 0) return;
    final success = await onConfirm(amount);
    if (!mounted) return;
    final wallet = context.read<WalletProvider>();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? 'Success!' : (wallet.errorMessage ?? 'Action failed.'))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletProvider>();
    final playerId = context.read<AuthProvider>().currentPlayer!.id;

    final content = wallet.isLoading && wallet.wallet == null
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: () => wallet.load(playerId),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                _BalanceHero(wallet: wallet.wallet, bank: wallet.bankAccount),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.arrow_upward_rounded),
                        label: const Text('Deposit'),
                        onPressed: () => _showAmountDialog(
                          title: 'Deposit to Bank',
                          onConfirm: (amount) => wallet.deposit(playerId, amount),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.arrow_downward_rounded),
                        label: const Text('Withdraw'),
                        onPressed: () => _showAmountDialog(
                          title: 'Withdraw from Bank',
                          onConfirm: (amount) => wallet.withdraw(playerId, amount),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.percent_rounded),
                    label: Text('Collect Interest (${((wallet.bankAccount?.interestRate ?? 0) * 100).toStringAsFixed(1)}%)'),
                    onPressed: () async {
                      final success = await wallet.collectInterest(playerId);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(success ? 'Interest collected!' : (wallet.errorMessage ?? 'Failed.'))),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 28),
                Text('Recent Transactions', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                if (wallet.recentTransactions.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No transactions yet.')),
                  )
                else
                  ...wallet.recentTransactions.map((t) => _TransactionTile(transaction: t)),
              ],
            ),
          );

    if (widget.embedded) {
      return Scaffold(appBar: AppBar(title: const Text('Wallet & Bank')), body: content);
    }
    return Scaffold(appBar: AppBar(title: const Text('Wallet & Bank')), body: content);
  }
}

class _BalanceHero extends StatelessWidget {
  final Wallet? wallet;
  final BankAccount? bank;

  const _BalanceHero({required this.wallet, required this.bank});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [scheme.primary, scheme.primaryContainer]),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total Net Worth', style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.85))),
          const SizedBox(height: 6),
          Text(
            '\$${((wallet?.cashBalance ?? 0) + (bank?.balance ?? 0)).toStringAsFixed(2)}',
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: scheme.onPrimary, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _MiniBalance(label: 'Cash', value: wallet?.cashBalance ?? 0, color: scheme.onPrimary),
              ),
              Container(width: 1, height: 36, color: scheme.onPrimary.withValues(alpha: 0.3)),
              Expanded(
                child: _MiniBalance(label: 'Bank (${bank?.accountNumber ?? '-'})', value: bank?.balance ?? 0, color: scheme.onPrimary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniBalance extends StatelessWidget {
  final String label;
  final double value;
  final Color color;

  const _MiniBalance({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: color.withValues(alpha: 0.85), fontSize: 12)),
        const SizedBox(height: 4),
        Text('\$${value.toStringAsFixed(2)}', style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 16)),
      ],
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final MoneyTransaction transaction;
  const _TransactionTile({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final isCredit = transaction.type == TransactionType.credit;
    final formatter = DateFormat('MMM d, h:mm a');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: (isCredit ? Colors.green : Colors.red).withValues(alpha: 0.15),
          child: Icon(isCredit ? Icons.add_rounded : Icons.remove_rounded, color: isCredit ? Colors.green : Colors.red),
        ),
        title: Text(transaction.description),
        subtitle: Text('${transaction.source.toUpperCase()} · ${formatter.format(transaction.createdAt)}'),
        trailing: Text(
          '${isCredit ? '+' : '-'}\$${transaction.amount.toStringAsFixed(2)}',
          style: TextStyle(color: isCredit ? Colors.green : Colors.red, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
