import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/models/farm_models.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/farm_provider.dart';
import '../../../providers/wallet_provider.dart';
import '../../routes/app_router.dart';
import '../../widgets/stat_card.dart';

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final playerId = context.read<AuthProvider>().currentPlayer!.id;
    context.read<WalletProvider>().load(playerId);
    context.read<FarmProvider>().load(playerId);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final wallet = context.watch<WalletProvider>();
    final farm = context.watch<FarmProvider>();
    final profile = auth.currentProfile!;

    final readyPlots = farm.plots.where((p) {
      if (p.cropId == null) return false;
      final crop = farm.cropById(p.cropId!);
      return p.state == PlotState.watered && p.isReadyToHarvest(crop.growthDurationSeconds);
    }).length;

    final growingPlots = farm.plots.where((p) => p.state == PlotState.planted || p.state == PlotState.watered).length;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          final playerId = auth.currentPlayer!.id;
          await Future.wait([wallet.load(playerId), farm.load(playerId)]);
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Welcome back,', style: Theme.of(context).textTheme.bodyMedium),
                      Text(
                        profile.displayName,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => Navigator.of(context).pushNamed(AppRoutes.settings),
                  icon: const Icon(Icons.settings_outlined),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    icon: Icons.payments_rounded,
                    label: 'Wallet',
                    value: wallet.wallet == null ? '—' : '\$${wallet.wallet!.cashBalance.toStringAsFixed(2)}',
                    color: Colors.green,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatCard(
                    icon: Icons.account_balance_rounded,
                    label: 'Bank',
                    value: wallet.bankAccount == null ? '—' : '\$${wallet.bankAccount!.balance.toStringAsFixed(2)}',
                    color: Colors.blue,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: StatCard(
                    icon: Icons.star_rounded,
                    label: 'Level',
                    value: '${profile.level}',
                    color: Colors.amber,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: StatCard(
                    icon: Icons.inventory_2_rounded,
                    label: 'Inventory Items',
                    value: '${farm.inventory.fold<int>(0, (sum, i) => sum + i.quantity)}',
                    color: Colors.deepOrange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text('City Alerts', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (readyPlots > 0)
              _AlertTile(
                icon: Icons.check_circle_rounded,
                color: Colors.green,
                text: '$readyPlots plot${readyPlots > 1 ? 's' : ''} ready to harvest!',
              ),
            if (growingPlots > 0)
              _AlertTile(
                icon: Icons.grass_rounded,
                color: Colors.teal,
                text: '$growingPlots crop${growingPlots > 1 ? 's' : ''} currently growing.',
              ),
            if (farm.inventory.isNotEmpty)
              _AlertTile(
                icon: Icons.storefront_rounded,
                color: Colors.orange,
                text: 'You have unsold produce - visit the Mandi to sell.',
              ),
            if (readyPlots == 0 && growingPlots == 0 && farm.inventory.isEmpty)
              _AlertTile(
                icon: Icons.info_outline_rounded,
                color: Colors.blueGrey,
                text: 'Your farm is empty. Head to the Farm tab to plant your first crop.',
              ),
            const SizedBox(height: 24),
            Text('Quick Actions', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.of(context).pushNamed(AppRoutes.mandi),
                    icon: const Icon(Icons.storefront_rounded),
                    label: const Text('Mandi'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;

  const _AlertTile({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: color),
              const SizedBox(width: 12),
              Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
            ],
          ),
        ),
      ),
    );
  }
}
