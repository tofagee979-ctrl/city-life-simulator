import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/models/player_model.dart';
import '../data/repositories/auth_repository.dart';
import '../data/repositories/farm_repository.dart';

enum AuthStatus { unknown, loggedOut, loggedInNoProfile, loggedIn }

class AuthProvider extends ChangeNotifier {
  final AuthRepository _authRepository = AuthRepository();
  final FarmRepository _farmRepository = FarmRepository();

  static const _prefsPlayerIdKey = 'cls_logged_in_player_id';

  AuthStatus status = AuthStatus.unknown;
  Player? currentPlayer;
  PlayerProfile? currentProfile;
  String? errorMessage;
  bool isLoading = false;

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final playerId = prefs.getInt(_prefsPlayerIdKey);

    if (playerId == null) {
      status = AuthStatus.loggedOut;
      notifyListeners();
      return;
    }

    final player = await _authRepository.getPlayerById(playerId);
    if (player == null) {
      await prefs.remove(_prefsPlayerIdKey);
      status = AuthStatus.loggedOut;
      notifyListeners();
      return;
    }

    currentPlayer = player;
    final profile = await _authRepository.getProfile(player.id);
    if (profile == null) {
      status = AuthStatus.loggedInNoProfile;
    } else {
      currentProfile = profile;
      await _farmRepository.ensurePlotsExist(player.id);
      status = AuthStatus.loggedIn;
    }
    notifyListeners();
  }

  Future<bool> register({
    required String username,
    required String email,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final player = await _authRepository.register(
        username: username,
        email: email,
        password: password,
      );
      await _persistSession(player.id);
      currentPlayer = player;
      status = AuthStatus.loggedInNoProfile;
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('AuthException: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String usernameOrEmail,
    required String password,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final player = await _authRepository.login(
        usernameOrEmail: usernameOrEmail,
        password: password,
      );
      await _persistSession(player.id);
      currentPlayer = player;

      final profile = await _authRepository.getProfile(player.id);
      if (profile == null) {
        status = AuthStatus.loggedInNoProfile;
      } else {
        currentProfile = profile;
        await _farmRepository.ensurePlotsExist(player.id);
        status = AuthStatus.loggedIn;
      }
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('AuthException: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> createPlayerProfile({
    required String displayName,
    required int avatarIndex,
  }) async {
    if (currentPlayer == null) return false;
    isLoading = true;
    notifyListeners();

    try {
      final profile = await _authRepository.createProfile(
        playerId: currentPlayer!.id,
        displayName: displayName,
        avatarIndex: avatarIndex,
      );
      currentProfile = profile;
      await _farmRepository.ensurePlotsExist(currentPlayer!.id);
      status = AuthStatus.loggedIn;
      return true;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _persistSession(int playerId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsPlayerIdKey, playerId);
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsPlayerIdKey);
    currentPlayer = null;
    currentProfile = null;
    status = AuthStatus.loggedOut;
    notifyListeners();
  }
}
