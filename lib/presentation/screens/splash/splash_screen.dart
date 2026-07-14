import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/auth_provider.dart';
import '../../routes/app_router.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
    _controller.forward();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final auth = context.read<AuthProvider>();
    // Minimum splash duration for a polished feel, run in parallel with
    // the real session restore work (not an artificial delay masking work).
    final results = await Future.wait([
      auth.restoreSession(),
      Future.delayed(const Duration(milliseconds: 1200)),
    ]);
    results; // ensure both complete
    if (!mounted) return;

    switch (auth.status) {
      case AuthStatus.loggedIn:
        Navigator.of(context).pushReplacementNamed(AppRoutes.home);
        break;
      case AuthStatus.loggedInNoProfile:
        Navigator.of(context).pushReplacementNamed(AppRoutes.createPlayer);
        break;
      default:
        Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.primaryContainer,
      body: Center(
        child: ScaleTransition(
          scale: _scale,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(color: scheme.primary.withValues(alpha: 0.4), blurRadius: 24, offset: const Offset(0, 8)),
                  ],
                ),
                child: Icon(Icons.location_city_rounded, size: 52, color: scheme.onPrimary),
              ),
              const SizedBox(height: 24),
              Text(
                'City Life Simulator',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: scheme.onPrimaryContainer,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Build. Farm. Trade. Thrive.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onPrimaryContainer.withValues(alpha: 0.8),
                    ),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3, color: scheme.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
