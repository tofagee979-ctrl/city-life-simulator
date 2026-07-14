import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/farm_provider.dart';
import '../../routes/app_router.dart';

class ProfileScreen extends StatelessWidget {
  final bool embedded;
  const ProfileScreen({super.key, this.embedded = false});

  static const _avatarIcons = [
    Icons.face_rounded,
    Icons.agriculture_rounded,
    Icons.storefront_rounded,
    Icons.engineering_rounded,
    Icons.local_police_rounded,
    Icons.medical_services_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final farm = context.watch<FarmProvider>();
    final profile = auth.currentProfile!;
    final player = auth.currentPlayer!;
    final scheme = Theme.of(context).colorScheme;

    final totalHarvested = farm.inventory.fold<int>(0, (sum, i) => sum + i.quantity);

    final body = ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Column(
            children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: scheme.primaryContainer,
                child: Icon(_avatarIcons[profile.avatarIndex % _avatarIcons.length], size: 48, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(height: 16),
              Text(profile.displayName, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
              Text('@${player.username}', style: Theme.of(context).textTheme.bodyMedium),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Level ${profile.level}', style: Theme.of(context).textTheme.titleMedium),
                    Text('${profile.xp % profile.xpForNextLevel} / ${profile.xpForNextLevel} XP'),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(value: profile.levelProgress, minHeight: 10),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: _InfoTile(label: 'Farm Plots', value: '${farm.plots.length}')),
            const SizedBox(width: 12),
            Expanded(child: _InfoTile(label: 'Produce in Storage', value: '$totalHarvested')),
          ],
        ),
        const SizedBox(height: 12),
        _InfoTile(label: 'Player since', value: DateFormat('MMMM d, yyyy').format(player.createdAt)),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.settings_outlined),
            label: const Text('Settings'),
            onPressed: () => Navigator.of(context).pushNamed(AppRoutes.settings),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log Out'),
            onPressed: () async {
              await context.read<AuthProvider>().logout();
              if (context.mounted) {
                Navigator.of(context).pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
              }
            },
          ),
        ),
      ],
    );

    if (embedded) {
      return Scaffold(appBar: AppBar(title: const Text('Profile')), body: body);
    }
    return Scaffold(appBar: AppBar(title: const Text('Profile')), body: body);
  }
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;
  const _InfoTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }
}
