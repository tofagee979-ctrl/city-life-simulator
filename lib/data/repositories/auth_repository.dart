import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import '../../core/database/database_helper.dart';
import '../models/player_model.dart';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}

class AuthRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  String _hashPassword(String password, String username) {
    // Per-user salt derived from username keeps this simple but avoids
    // identical passwords producing identical hashes across accounts.
    final bytes = utf8.encode('$username::$password::cls_salt_v1');
    return sha256.convert(bytes).toString();
  }

  Future<Player> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final db = await _dbHelper.database;

    final existing = await db.query(
      'players',
      where: 'username = ? OR email = ?',
      whereArgs: [username, email],
    );
    if (existing.isNotEmpty) {
      throw AuthException('Username or email is already registered.');
    }

    final now = DateTime.now().toIso8601String();
    final passwordHash = _hashPassword(password, username);

    final id = await db.insert('players', {
      'username': username,
      'email': email,
      'password_hash': passwordHash,
      'created_at': now,
    });

    // New player starts with a wallet and bank account (starting capital).
    await db.insert('wallet', {
      'player_id': id,
      'cash_balance': 500.0,
      'updated_at': now,
    });

    final accountNumber = 'CLS${id.toString().padLeft(6, '0')}${DateTime.now().millisecondsSinceEpoch % 1000}';
    await db.insert('bank_accounts', {
      'player_id': id,
      'account_number': accountNumber,
      'balance': 0.0,
      'interest_rate': 0.04,
      'updated_at': now,
    });

    await db.insert('transactions', {
      'player_id': id,
      'type': 'credit',
      'category': 'starting_capital',
      'amount': 500.0,
      'balance_after': 500.0,
      'source': 'wallet',
      'description': 'Starting capital for new player',
      'created_at': now,
    });

    return Player.fromMap((await db.query('players', where: 'id = ?', whereArgs: [id])).first);
  }

  Future<Player> login({
    required String usernameOrEmail,
    required String password,
  }) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'players',
      where: 'username = ? OR email = ?',
      whereArgs: [usernameOrEmail, usernameOrEmail],
    );

    if (rows.isEmpty) {
      throw AuthException('No account found for "$usernameOrEmail".');
    }

    final player = Player.fromMap(rows.first);
    final hash = _hashPassword(password, player.username);

    if (hash != player.passwordHash) {
      throw AuthException('Incorrect password.');
    }

    return player;
  }

  Future<PlayerProfile?> getProfile(int playerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'player_profile',
      where: 'player_id = ?',
      whereArgs: [playerId],
    );
    if (rows.isEmpty) return null;
    return PlayerProfile.fromMap(rows.first);
  }

  Future<PlayerProfile> createProfile({
    required int playerId,
    required String displayName,
    required int avatarIndex,
  }) async {
    final db = await _dbHelper.database;
    final now = DateTime.now().toIso8601String();

    await db.insert(
      'player_profile',
      {
        'player_id': playerId,
        'display_name': displayName,
        'avatar_index': avatarIndex,
        'level': 1,
        'xp': 0,
        'created_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    return (await getProfile(playerId))!;
  }

  Future<Player?> getPlayerById(int playerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query('players', where: 'id = ?', whereArgs: [playerId]);
    if (rows.isEmpty) return null;
    return Player.fromMap(rows.first);
  }
}
