import 'package:flutter/material.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/create_player_screen.dart';
import '../screens/home/home_shell.dart';
import '../screens/settings/settings_screen.dart';
import '../screens/mandi/mandi_screen.dart';

class AppRoutes {
  static const splash = '/';
  static const login = '/login';
  static const register = '/register';
  static const createPlayer = '/create-player';
  static const home = '/home';
  static const settings = '/settings';
  static const mandi = '/mandi';

  static Map<String, WidgetBuilder> routes = {
    splash: (_) => const SplashScreen(),
    login: (_) => const LoginScreen(),
    register: (_) => const RegisterScreen(),
    createPlayer: (_) => const CreatePlayerScreen(),
    home: (_) => const HomeShell(),
    settings: (_) => const SettingsScreen(),
    mandi: (_) => const MandiScreen(),
  };
}
