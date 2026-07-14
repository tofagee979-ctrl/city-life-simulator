import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../data/models/farm_models.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/farm_provider.dart';
import '../../routes/app_router.dart';

class VegetableFarmScreen extends StatefulWidget {
  final bool embedded;
  const VegetableFarmScreen({super.key, this.embedded = false});

  @override
  State<VegetableFarmScreen> createState() => _VegetableFarmScreenState();
}

class _VegetableFarmScreenState extends State<VegetableFarmScreen> {
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final playerId = context.read<AuthProvider>().currentPlayer!.id;
    context.read<FarmProvider>().load(playerId);
  }

  Future<void> _showPlantDialog(int plotId) async {
    final farm = context.read<FarmProvider>();
    final playerId = context.read<AuthProvider>().currentPlayer!.id;

    final crop = await showModalBottomSheet<Crop>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Choose a crop to plant', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                ...farm.crops.map((c) => ListTile(
                      leading: const Icon(Icons.eco_rounded, color: Colors.green),
                      title: Text(c.name),
                      subtitle: Text('Seed: \$${c.seedCost.toStringAsFixed(2)} · Grows in ${c.growthDurationSeconds ~/ 60}m ${c.growthDurationSeconds % 60}s · Yields ${c.yieldQuantity}'),
                      onTap: () => Navigator.of(context).pop(c),
                    )),
              ],
            ),
          ),
        );
      },
    );

    if (crop == null) return;

    final success = await farm.plant(playerId, plotId, crop);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? farm.lastActionMessage! : farm.errorMessage!)),
    );
  }

  Future<void> _water(int plotId) async {
    final farm = context.read<FarmProvider>();
    final playerId = context.read<AuthProvider>().currentPlayer!.id;
    final success = await farm.water(playerId, plotId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? farm.lastActionMessage! : farm.errorMessage!)),
    );
  }

  Future<void> _harvest(int plotId) async {
    final farm = context.read<FarmProvider>();
    final playerId = context.read<AuthProvider>().currentPlayer!.id;
    final success = await farm.harvest(playerId, plotId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? farm.lastActionMessage! : farm.errorMessage!)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final farm = context.watch<FarmProvider>();

    final body = farm.isLoading && farm.plots.isEmpty
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: () => farm.load(context.read<AuthProvider>().currentPlayer!.id),
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.85,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
              itemCount: farm.plots.length,
              itemBuilder: (context, index) => _PlotCard(
                plot: farm.plots[index],
                crop: farm.plots[index].cropId != null ? farm.cropById(farm.plots[index].cropId!) : null,
                onPlant: () => _showPlantDialog(farm.plots[index].id),
                onWater: () => _water(farm.plots[index].id),
                onHarvest: () => _harvest(farm.plots[index].id),
              ),
            ),
          );

    if (widget.embedded) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Vegetable Farm'),
          actions: [
            IconButton(
              icon: const Icon(Icons.storefront_rounded),
              tooltip: 'Go to Mandi',
              onPressed: () => Navigator.of(context).pushNamed(AppRoutes.mandi),
            ),
          ],
        ),
        body: body,
      );
    }

    return Scaffold(appBar: AppBar(title: const Text('Vegetable Farm')), body: body);
  }
}

class _PlotCard extends StatelessWidget {
  final FarmPlot plot;
  final Crop? crop;
  final VoidCallback onPlant;
  final VoidCallback onWater;
  final VoidCallback onHarvest;

  const _PlotCard({
    required this.plot,
    required this.crop,
    required this.onPlant,
    required this.onWater,
    required this.onHarvest,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (plot.state == PlotState.empty || crop == null) {
      return Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onPlant,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_circle_outline_rounded, size: 36, color: scheme.primary),
                const SizedBox(height: 8),
                Text('Plot ${plot.plotIndex + 1}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                Text('Tap to plant', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.primary)),
              ],
            ),
          ),
        ),
      );
    }

    final progress = plot.progress(crop!.growthDurationSeconds);
    final ready = plot.isReadyToHarvest(crop!.growthDurationSeconds);
    final needsWater = plot.state == PlotState.planted;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.eco_rounded, color: ready ? Colors.green : Colors.brown, size: 20),
                const SizedBox(width: 6),
                Expanded(child: Text(crop!.name, style: Theme.of(context).textTheme.titleSmall)),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: progress, minHeight: 8),
            ),
            const SizedBox(height: 6),
            Text(
              ready ? 'Ready!' : '${(progress * 100).toStringAsFixed(0)}% grown',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Spacer(),
            if (needsWater)
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: onWater,
                  icon: const Icon(Icons.water_drop_rounded, size: 18),
                  label: const Text('Water'),
                ),
              )
            else if (ready)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onHarvest,
                  icon: const Icon(Icons.agriculture_rounded, size: 18),
                  label: const Text('Harvest'),
                ),
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: null,
                  child: Text('Growing...', style: Theme.of(context).textTheme.bodySmall),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
