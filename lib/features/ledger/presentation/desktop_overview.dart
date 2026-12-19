import 'package:material_ui/material_ui.dart';

import '../../../app/currency_scope.dart';
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';

class DesktopOverview extends StatelessWidget {
  const DesktopOverview({
    super.key,
    required this.data,
    required this.onOpenHistory,
    required this.onOpenWallets,
    required this.onOpenInsights,
  });

  final LedgerSnapshot data;
  final VoidCallback onOpenHistory, onOpenWallets, onOpenInsights;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = CurrencyScope.of(context);
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsets.all(28),
      children: [
        Text('Overview', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Overall balance'),
                Text(
                  currency.format(data.totalBalance),
                  style: theme.textTheme.headlineLarge,
                ),
                const SizedBox(height: 16),
                Text(
                  'Income this month  ${currency.format(data.total(EntryKind.income, now))}',
                ),
                Text(
                  'Spent this month  ${currency.format(data.total(EntryKind.expense, now))}',
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: onOpenInsights,
                  child: const Text('View insights'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('Wallets', style: theme.textTheme.titleLarge),
        for (final wallet in data.activeWallets.take(4))
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.account_balance_wallet_outlined),
            title: Text(wallet.name),
            subtitle: Text(currency.format(data.balance(wallet.id))),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onOpenWallets,
            child: const Text('View wallets'),
          ),
        ),
        const SizedBox(height: 20),
        Text('Recent transactions', style: theme.textTheme.titleLarge),
        if (data.entries.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('No transactions yet.'),
          ),
        for (final entry in data.entries.take(5))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(entry.title),
            subtitle: Text(entry.kind),
            trailing: Text(currency.format(entry.amount)),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: onOpenHistory,
            child: const Text('Search transactions'),
          ),
        ),
      ],
    );
  }
}
