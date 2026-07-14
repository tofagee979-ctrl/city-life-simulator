import '../../core/database/database_helper.dart';
import '../models/farm_models.dart';
import 'wallet_repository.dart';

class FarmActionException implements Exception {
  final String message;
  FarmActionException(this.message);
  @override
  String toString() => message;
}

class FarmRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  final WalletRepository _walletRepository = WalletRepository();

  static const int startingPlotCount = 6;

  Future<List<Crop>> getCrops() async {
    final db = await _dbHelper.database;
    final rows = await db.query('crops', orderBy: 'seed_cost ASC');
    return rows.map(Crop.fromMap).toList();
  }

  Future<Crop> getCrop(int cropId) async {
    final db = await _dbHelper.database;
    final rows = await db.query('crops', where: 'id = ?', whereArgs: [cropId]);
    return Crop.fromMap(rows.first);
  }

  /// Ensures the player has their starting plots. Idempotent.
  Future<void> ensurePlotsExist(int playerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query('farm_plots', where: 'player_id = ?', whereArgs: [playerId]);
    if (rows.isNotEmpty) return;

    for (var i = 0; i < startingPlotCount; i++) {
      await db.insert('farm_plots', {
        'player_id': playerId,
        'plot_index': i,
        'crop_id': null,
        'state': 'empty',
        'planted_at': null,
        'watered_at': null,
        'ready_at': null,
      });
    }
  }

  Future<List<FarmPlot>> getPlots(int playerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'farm_plots',
      where: 'player_id = ?',
      whereArgs: [playerId],
      orderBy: 'plot_index ASC',
    );
    return rows.map(FarmPlot.fromMap).toList();
  }

  Future<void> plantCrop({
    required int playerId,
    required int plotId,
    required Crop crop,
  }) async {
    final db = await _dbHelper.database;
    final plotRows = await db.query('farm_plots', where: 'id = ?', whereArgs: [plotId]);
    if (plotRows.isEmpty) throw FarmActionException('Plot not found.');

    final plot = FarmPlot.fromMap(plotRows.first);
    if (plot.state != PlotState.empty && plot.state != PlotState.withered) {
      throw FarmActionException('This plot already has a crop growing.');
    }

    // Deduct seed cost from wallet - real money movement, not fake.
    await _walletRepository.debitWallet(
      playerId,
      crop.seedCost,
      category: 'seed_purchase',
      description: 'Bought ${crop.name} seeds',
    );

    final now = DateTime.now();
    await db.update(
      'farm_plots',
      {
        'crop_id': crop.id,
        'state': 'planted',
        'planted_at': now.toIso8601String(),
        'watered_at': null,
        'ready_at': now.add(Duration(seconds: crop.growthDurationSeconds)).toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [plotId],
    );
  }

  /// Watering doesn't change real timing in Phase 1 (that would fake
  /// progress); instead it marks the plot as watered, which is required
  /// before harvest is allowed. This keeps the mechanic real: skip
  /// watering and the crop will wither instead of yielding a harvest.
  Future<void> waterPlot(int plotId) async {
    final db = await _dbHelper.database;
    final plotRows = await db.query('farm_plots', where: 'id = ?', whereArgs: [plotId]);
    if (plotRows.isEmpty) throw FarmActionException('Plot not found.');

    final plot = FarmPlot.fromMap(plotRows.first);
    if (plot.state != PlotState.planted) {
      throw FarmActionException('This plot is not ready to be watered.');
    }

    await db.update(
      'farm_plots',
      {'state': 'watered', 'watered_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [plotId],
    );
  }

  /// Harvests a plot, adding yield to the player's inventory. Requires the
  /// crop to be watered and its real-time growth duration to have elapsed.
  /// If the growth window has passed without watering, the crop withers
  /// and no yield is produced (mirrors the real consequence of neglect).
  Future<int> harvestPlot({required int playerId, required int plotId}) async {
    final db = await _dbHelper.database;
    final plotRows = await db.query('farm_plots', where: 'id = ?', whereArgs: [plotId]);
    if (plotRows.isEmpty) throw FarmActionException('Plot not found.');

    final plot = FarmPlot.fromMap(plotRows.first);
    if (plot.cropId == null || plot.plantedAt == null) {
      throw FarmActionException('Nothing is planted here.');
    }

    final crop = await getCrop(plot.cropId!);
    final elapsedReady = plot.isReadyToHarvest(crop.growthDurationSeconds);

    if (!elapsedReady) {
      throw FarmActionException('This crop is still growing.');
    }

    if (plot.state != PlotState.watered) {
      // Withered: neglect has a real consequence, no yield, plot resets.
      await db.update(
        'farm_plots',
        {
          'crop_id': null,
          'state': 'empty',
          'planted_at': null,
          'watered_at': null,
          'ready_at': null,
        },
        where: 'id = ?',
        whereArgs: [plotId],
      );
      throw FarmActionException(
        '${crop.name} withered from lack of water. No harvest. Plot is reset.',
      );
    }

    // Add yield to inventory (insert or increment).
    final now = DateTime.now().toIso8601String();
    final existing = await db.query(
      'inventory',
      where: 'player_id = ? AND item_type = ? AND item_id = ?',
      whereArgs: [playerId, 'crop', crop.id],
    );

    if (existing.isEmpty) {
      await db.insert('inventory', {
        'player_id': playerId,
        'item_type': 'crop',
        'item_id': crop.id,
        'item_name': crop.name,
        'quantity': crop.yieldQuantity,
        'updated_at': now,
      });
    } else {
      final currentQty = existing.first['quantity'] as int;
      await db.update(
        'inventory',
        {'quantity': currentQty + crop.yieldQuantity, 'updated_at': now},
        where: 'player_id = ? AND item_type = ? AND item_id = ?',
        whereArgs: [playerId, 'crop', crop.id],
      );
    }

    // Reset plot to empty so it can be replanted.
    await db.update(
      'farm_plots',
      {
        'crop_id': null,
        'state': 'empty',
        'planted_at': null,
        'watered_at': null,
        'ready_at': null,
      },
      where: 'id = ?',
      whereArgs: [plotId],
    );

    return crop.yieldQuantity;
  }

  Future<List<InventoryItem>> getInventory(int playerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'inventory',
      where: 'player_id = ? AND quantity > 0',
      whereArgs: [playerId],
      orderBy: 'item_name ASC',
    );
    return rows.map(InventoryItem.fromMap).toList();
  }
}
