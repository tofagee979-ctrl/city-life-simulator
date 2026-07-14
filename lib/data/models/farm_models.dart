enum PlotState { empty, planted, watered, ready, withered }

PlotState plotStateFromString(String value) {
  switch (value) {
    case 'planted':
      return PlotState.planted;
    case 'watered':
      return PlotState.watered;
    case 'ready':
      return PlotState.ready;
    case 'withered':
      return PlotState.withered;
    case 'empty':
    default:
      return PlotState.empty;
  }
}

String plotStateToString(PlotState state) => state.name;

class Crop {
  final int id;
  final String name;
  final double seedCost;
  final int growthDurationSeconds;
  final double baseSellPrice;
  final int yieldQuantity;
  final String iconCode;

  Crop({
    required this.id,
    required this.name,
    required this.seedCost,
    required this.growthDurationSeconds,
    required this.baseSellPrice,
    required this.yieldQuantity,
    required this.iconCode,
  });

  factory Crop.fromMap(Map<String, Object?> map) {
    return Crop(
      id: map['id'] as int,
      name: map['name'] as String,
      seedCost: (map['seed_cost'] as num).toDouble(),
      growthDurationSeconds: map['growth_duration_seconds'] as int,
      baseSellPrice: (map['base_sell_price'] as num).toDouble(),
      yieldQuantity: map['yield_quantity'] as int,
      iconCode: map['icon_code'] as String,
    );
  }
}

class FarmPlot {
  final int id;
  final int playerId;
  final int plotIndex;
  final int? cropId;
  final PlotState state;
  final DateTime? plantedAt;
  final DateTime? wateredAt;
  final DateTime? readyAt;

  FarmPlot({
    required this.id,
    required this.playerId,
    required this.plotIndex,
    required this.cropId,
    required this.state,
    required this.plantedAt,
    required this.wateredAt,
    required this.readyAt,
  });

  factory FarmPlot.fromMap(Map<String, Object?> map) {
    return FarmPlot(
      id: map['id'] as int,
      playerId: map['player_id'] as int,
      plotIndex: map['plot_index'] as int,
      cropId: map['crop_id'] as int?,
      state: plotStateFromString(map['state'] as String),
      plantedAt: map['planted_at'] == null
          ? null
          : DateTime.parse(map['planted_at'] as String),
      wateredAt: map['watered_at'] == null
          ? null
          : DateTime.parse(map['watered_at'] as String),
      readyAt: map['ready_at'] == null
          ? null
          : DateTime.parse(map['ready_at'] as String),
    );
  }

  /// Returns actual real-time progress toward harvest, 0.0 -> 1.0.
  double progress(int growthDurationSeconds) {
    if (plantedAt == null) return 0;
    final elapsed = DateTime.now().difference(plantedAt!).inSeconds;
    final ratio = elapsed / growthDurationSeconds;
    return ratio.clamp(0.0, 1.0);
  }

  bool isReadyToHarvest(int growthDurationSeconds) {
    if (plantedAt == null) return false;
    return DateTime.now().isAfter(
      plantedAt!.add(Duration(seconds: growthDurationSeconds)),
    );
  }
}

class InventoryItem {
  final int id;
  final int playerId;
  final String itemType;
  final int itemId;
  final String itemName;
  final int quantity;
  final DateTime updatedAt;

  InventoryItem({
    required this.id,
    required this.playerId,
    required this.itemType,
    required this.itemId,
    required this.itemName,
    required this.quantity,
    required this.updatedAt,
  });

  factory InventoryItem.fromMap(Map<String, Object?> map) {
    return InventoryItem(
      id: map['id'] as int,
      playerId: map['player_id'] as int,
      itemType: map['item_type'] as String,
      itemId: map['item_id'] as int,
      itemName: map['item_name'] as String,
      quantity: map['quantity'] as int,
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

class MarketPrice {
  final int itemId;
  final String itemName;
  final double currentPrice;
  final double basePrice;
  final DateTime lastUpdated;

  MarketPrice({
    required this.itemId,
    required this.itemName,
    required this.currentPrice,
    required this.basePrice,
    required this.lastUpdated,
  });

  factory MarketPrice.fromMap(Map<String, Object?> map) {
    return MarketPrice(
      itemId: map['item_id'] as int,
      itemName: map['item_name'] as String,
      currentPrice: (map['current_price'] as num).toDouble(),
      basePrice: (map['base_price'] as num).toDouble(),
      lastUpdated: DateTime.parse(map['last_updated'] as String),
    );
  }
}
