import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Central SQLite database access point for City Life Simulator.
///
/// This is a singleton. All repositories go through this class to obtain
/// a [Database] handle. Schema creation and seed data live here so the
/// database is always in a known, consistent state on first launch.
class DatabaseHelper {
  DatabaseHelper._internal();
  static final DatabaseHelper instance = DatabaseHelper._internal();

  static Database? _database;

  static const int _dbVersion = 1;
  static const String _dbName = 'city_life_simulator.db';

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final databasesPath = await getDatabasesPath();
    final dbPath = join(databasesPath, _dbName);

    return openDatabase(
      dbPath,
      version: _dbVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    // ---------------------------------------------------------------
    // PLAYERS / AUTH
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE players (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // ---------------------------------------------------------------
    // PLAYER PROFILE (created during "Create Player" step)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE player_profile (
        player_id INTEGER PRIMARY KEY,
        display_name TEXT NOT NULL,
        avatar_index INTEGER NOT NULL DEFAULT 0,
        level INTEGER NOT NULL DEFAULT 1,
        xp INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (player_id) REFERENCES players (id) ON DELETE CASCADE
      )
    ''');

    // ---------------------------------------------------------------
    // WALLET (cash on hand)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE wallet (
        player_id INTEGER PRIMARY KEY,
        cash_balance REAL NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (player_id) REFERENCES players (id) ON DELETE CASCADE
      )
    ''');

    // ---------------------------------------------------------------
    // BANK ACCOUNT
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE bank_accounts (
        player_id INTEGER PRIMARY KEY,
        account_number TEXT NOT NULL UNIQUE,
        balance REAL NOT NULL DEFAULT 0,
        interest_rate REAL NOT NULL DEFAULT 0.04,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (player_id) REFERENCES players (id) ON DELETE CASCADE
      )
    ''');

    // ---------------------------------------------------------------
    // TRANSACTIONS (immutable ledger - wallet AND bank flow through here)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        player_id INTEGER NOT NULL,
        type TEXT NOT NULL,        -- credit | debit
        category TEXT NOT NULL,    -- farm_sale, seed_purchase, bank_deposit, bank_withdraw, bank_transfer, interest
        amount REAL NOT NULL,
        balance_after REAL NOT NULL,
        source TEXT NOT NULL,      -- wallet | bank
        description TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (player_id) REFERENCES players (id) ON DELETE CASCADE
      )
    ''');

    // ---------------------------------------------------------------
    // CROPS (master data - what can be grown)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE crops (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        seed_cost REAL NOT NULL,
        growth_duration_seconds INTEGER NOT NULL,
        base_sell_price REAL NOT NULL,
        yield_quantity INTEGER NOT NULL,
        icon_code TEXT NOT NULL
      )
    ''');

    // ---------------------------------------------------------------
    // FARM PLOTS (each player owns a fixed number of plots to start)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE farm_plots (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        player_id INTEGER NOT NULL,
        plot_index INTEGER NOT NULL,
        crop_id INTEGER,
        state TEXT NOT NULL DEFAULT 'empty', -- empty | planted | watered | ready | withered
        planted_at TEXT,
        watered_at TEXT,
        ready_at TEXT,
        FOREIGN KEY (player_id) REFERENCES players (id) ON DELETE CASCADE,
        FOREIGN KEY (crop_id) REFERENCES crops (id),
        UNIQUE (player_id, plot_index)
      )
    ''');

    // ---------------------------------------------------------------
    // INVENTORY (harvested crops sitting in the player's storage)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE inventory (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        player_id INTEGER NOT NULL,
        item_type TEXT NOT NULL,   -- crop
        item_id INTEGER NOT NULL, -- references crops.id
        item_name TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (player_id) REFERENCES players (id) ON DELETE CASCADE,
        UNIQUE (player_id, item_type, item_id)
      )
    ''');

    // ---------------------------------------------------------------
    // MANDI MARKET PRICES (fluctuating buy prices offered by the mandi)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE market_prices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        item_id INTEGER NOT NULL UNIQUE,
        item_name TEXT NOT NULL,
        current_price REAL NOT NULL,
        base_price REAL NOT NULL,
        last_updated TEXT NOT NULL,
        FOREIGN KEY (item_id) REFERENCES crops (id)
      )
    ''');

    // ---------------------------------------------------------------
    // MANDI STOCK (what the mandi has bought from all players so far)
    // ---------------------------------------------------------------
    batch.execute('''
      CREATE TABLE mandi_stock (
        item_id INTEGER PRIMARY KEY,
        item_name TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (item_id) REFERENCES crops (id)
      )
    ''');

    await batch.commit(noResult: true);

    await _seedCrops(db);
  }

  Future<void> _seedCrops(Database db) async {
    final now = DateTime.now().toIso8601String();

    // Real, balanced starter crop data for the Vegetable Farm.
    // growth_duration_seconds is short enough to be playable/testable
    // (real-time based growth, no fake instant timers).
    final crops = <Map<String, Object?>>[
      {
        'name': 'Tomato',
        'seed_cost': 20.0,
        'growth_duration_seconds': 120,
        'base_sell_price': 8.0,
        'yield_quantity': 12,
        'icon_code': 'tomato',
      },
      {
        'name': 'Potato',
        'seed_cost': 15.0,
        'growth_duration_seconds': 180,
        'base_sell_price': 6.0,
        'yield_quantity': 15,
        'icon_code': 'potato',
      },
      {
        'name': 'Carrot',
        'seed_cost': 12.0,
        'growth_duration_seconds': 90,
        'base_sell_price': 5.0,
        'yield_quantity': 10,
        'icon_code': 'carrot',
      },
      {
        'name': 'Wheat',
        'seed_cost': 25.0,
        'growth_duration_seconds': 240,
        'base_sell_price': 10.0,
        'yield_quantity': 20,
        'icon_code': 'wheat',
      },
    ];

    for (final crop in crops) {
      final id = await db.insert('crops', crop);
      await db.insert('market_prices', {
        'item_id': id,
        'item_name': crop['name'],
        'current_price': crop['base_sell_price'],
        'base_price': crop['base_sell_price'],
        'last_updated': now,
      });
      await db.insert('mandi_stock', {
        'item_id': id,
        'item_name': crop['name'],
        'quantity': 0,
        'updated_at': now,
      });
    }
  }

  Future<void> resetDatabase() async {
    final db = await database;
    await db.close();
    _database = null;
    final databasesPath = await getDatabasesPath();
    final dbPath = join(databasesPath, _dbName);
    await deleteDatabase(dbPath);
  }
}
