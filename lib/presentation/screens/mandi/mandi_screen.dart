import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/models/farm_models.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/farm_provider.dart';
import '../../../providers/market_provider.dart';

class MandiScreen extends StatefulWidget {
  const MandiScreen({super.key});

  @override
  State<MandiScreen> createState() => _MandiScreenState();
}

class _MandiScreenState extends State<MandiScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final playerId = context.read<AuthProvider>().currentPlayer!.id;
    context.read<MarketProvider>().load();
    context.read<FarmProvider>().load(playerId);
  }

  Future<void> _showSellDialog(InventoryItem item, MarketPrice price) async {
    final controller = TextEditingController(text: item.quantity.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Sell ${item.itemName}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Current price: \$${price.currentPrice.toStringAsFixed(2)} / unit'),
              Text('You have: ${item.quantity}'),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Quantity to sell'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final qty = int.tryParse(controller.text) ?? 0;
                Navigator.of(context).pop(qty);
              },
              child: const Text('Sell'),
            ),
          ],
        );
      },
    );

    if (result == null || result <= 0) return;
    if (result > item.quantity) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You do not have that much in stock.')),
      );
      return;
    }

    final market = context.read<MarketProvider>();
    final playerId = context.read<AuthProvider>().currentPlayer!.id;

    final success = await market.sell(
      playerId: playerId,
      itemId: item.itemId,
      itemName: item.itemName,
      quantity: result,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? market.lastActionMessage! : market.errorMessage!)),
    );

    if (success) {
      await context.read<FarmProvider>().load(playerId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final market = context.watch<MarketProvider>();
    final farm = context.watch<FarmProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Mandi - Wholesale Market')),
      body: market.isLoading && market.prices.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('Your Inventory', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                if (farm.inventory.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No produce to sell yet. Harvest crops from your farm first.')),
                  )
                else
                  ...farm.inventory.map((item) {
                    final price = market.prices.firstWhere((p) => p.itemId == item.itemId);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.eco_rounded)),
                        title: Text(item.itemName),
                        subtitle: Text('Qty: ${item.quantity} · Price: \$${price.currentPrice.toStringAsFixed(2)}/unit'),
                        trailing: FilledButton(
                          onPressed: () => _showSellDialog(item, price),
                          child: const Text('Sell'),
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 24),
                Text('Live Market Prices', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                ...market.prices.map((p) {
                  final delta = p.currentPrice - p.basePrice;
                  final isUp = delta >= 0;
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(isUp ? Icons.trending_up_rounded : Icons.trending_down_rounded, color: isUp ? Colors.green : Colors.red),
                      title: Text(p.itemName),
                      trailing: Text(
                        '\$${p.currentPrice.toStringAsFixed(2)}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}
