import '../../core/database/database_helper.dart';
import '../models/farm_models.dart';
import 'wallet_repository.dart';

class MarketActionException implements Exception {
  final String message;
  MarketActionException(this.message);
  @override
  String toString() => message;
}

/// The Mandi is the first buyer in the supply chain: Farm -> Mandi -> Mall
/// -> Grocery -> Restaurant/Home. This repository implements real supply
/// and demand: every sale increases mandi_stock for that crop and pushes
/// the price down slightly (more supply = lower price), simulating a
/// live market rather than a fixed price list.
class MarketRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  final WalletRepository _walletRepository = WalletRepository();

  static const double _priceElasticity = 0.004; // price drop per unit sold
  static const double _minPriceFactor = 0.4; // price floor vs base price

  Future<List<MarketPrice>> getMarketPrices() async {
    final db = await _dbHelper.database;
    final rows = await db.query('market_prices', orderBy: 'item_name ASC');
    return rows.map(MarketPrice.fromMap).toList();
  }

  Future<int> getMandiStock(int itemId) async {
    final db = await _dbHelper.database;
    final rows = await db.query('mandi_stock', where: 'item_id = ?', whereArgs: [itemId]);
    if (rows.isEmpty) return 0;
    return rows.first['quantity'] as int;
  }

  /// Sells [quantity] units of [itemId] from the player's inventory to the
  /// Mandi at the current market price. Returns the total amount paid.
  Future<double> sellToMandi({
    required int playerId,
    required int itemId,
    required String itemName,
    required int quantity,
  }) async {
    if (quantity <= 0) {
      throw MarketActionException('Quantity must be greater than zero.');
    }

    final db = await _dbHelper.database;

    final invRows = await db.query(
      'inventory',
      where: 'player_id = ? AND item_type = ? AND item_id = ?',
      whereArgs: [playerId, 'crop', itemId],
    );
    if (invRows.isEmpty || (invRows.first['quantity'] as int) < quantity) {
      throw MarketActionException('Not enough $itemName in inventory.');
    }

    final priceRows = await db.query('market_prices', where: 'item_id = ?', whereArgs: [itemId]);
    final marketPrice = MarketPrice.fromMap(priceRows.first);

    final totalPaid = marketPrice.currentPrice * quantity;

    // 1. Reduce player inventory.
    final currentQty = invRows.first['quantity'] as int;
    await db.update(
      'inventory',
      {'quantity': currentQty - quantity, 'updated_at': DateTime.now().toIso8601String()},
      where: 'player_id = ? AND item_type = ? AND item_id = ?',
      whereArgs: [playerId, 'crop', itemId],
    );

    // 2. Increase mandi stock.
    final stockRows = await db.query('mandi_stock', where: 'item_id = ?', whereArgs: [itemId]);
    final currentStock = stockRows.isEmpty ? 0 : stockRows.first['quantity'] as int;
    await db.update(
      'mandi_stock',
      {'quantity': currentStock + quantity, 'updated_at': DateTime.now().toIso8601String()},
      where: 'item_id = ?',
      whereArgs: [itemId],
    );

    // 3. Push price down based on new supply (real elasticity model).
    final priceFactor = (1 - (_priceElasticity * quantity)).clamp(_minPriceFactor, 1.0);
    final newPrice = (marketPrice.currentPrice * priceFactor).clamp(
      marketPrice.basePrice * _minPriceFactor,
      marketPrice.basePrice * 1.5,
    );
    await db.update(
      'market_prices',
      {'current_price': newPrice, 'last_updated': DateTime.now().toIso8601String()},
      where: 'item_id = ?',
      whereArgs: [itemId],
    );

    // 4. Pay the player - real wallet credit through the shared ledger.
    await _walletRepository.creditWallet(
      playerId,
      totalPaid,
      category: 'farm_sale',
      description: 'Sold $quantity x $itemName to Mandi',
    );

    return totalPaid;
  }

  /// Prices drift back up slowly over time toward base price if nobody
  /// sells (real market recovery). Safe to call on screen open.
  Future<void> recoverPricesOverTime() async {
    final db = await _dbHelper.database;
    final rows = await db.query('market_prices');

    for (final row in rows) {
      final price = MarketPrice.fromMap(row);
      final minutesSinceUpdate = DateTime.now().difference(price.lastUpdated).inMinutes;
      if (minutesSinceUpdate < 1) continue;

      final recoveryStep = price.basePrice * 0.01 * minutesSinceUpdate;
      final newPrice = (price.currentPrice + recoveryStep).clamp(
        price.basePrice * _minPriceFactor,
        price.basePrice,
      );

      if (newPrice != price.currentPrice) {
        await db.update(
          'market_prices',
          {'current_price': newPrice, 'last_updated': DateTime.now().toIso8601String()},
          where: 'item_id = ?',
          whereArgs: [price.itemId],
        );
      }
    }
  }
}
