import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/models/farm_models.dart';
import '../data/repositories/farm_repository.dart';

class FarmProvider extends ChangeNotifier {
  final FarmRepository _farmRepository = FarmRepository();

  List<FarmPlot> plots = [];
  List<Crop> crops = [];
  List<InventoryItem> inventory = [];
  bool isLoading = false;
  String? errorMessage;
  String? lastActionMessage;

  Timer? _tickTimer;

  Future<void> load(int playerId) async {
    isLoading = true;
    notifyListeners();

    await _farmRepository.ensurePlotsExist(playerId);
    crops = await _farmRepository.getCrops();
    plots = await _farmRepository.getPlots(playerId);
    inventory = await _farmRepository.getInventory(playerId);

    isLoading = false;
    notifyListeners();

    // Refresh plot growth progress once a second so progress bars are
    // driven by real elapsed time, not a fake animation.
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
  }

  Crop cropById(int id) => crops.firstWhere((c) => c.id == id);

  Future<bool> plant(int playerId, int plotId, Crop crop) async {
    errorMessage = null;
    try {
      await _farmRepository.plantCrop(playerId: playerId, plotId: plotId, crop: crop);
      lastActionMessage = 'Planted ${crop.name}.';
      await load(playerId);
      return true;
    } catch (e) {
      errorMessage = _cleanMessage(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> water(int playerId, int plotId) async {
    errorMessage = null;
    try {
      await _farmRepository.waterPlot(plotId);
      lastActionMessage = 'Plot watered.';
      await load(playerId);
      return true;
    } catch (e) {
      errorMessage = _cleanMessage(e);
      notifyListeners();
      return false;
    }
  }

  Future<bool> harvest(int playerId, int plotId) async {
    errorMessage = null;
    try {
      final yieldQty = await _farmRepository.harvestPlot(playerId: playerId, plotId: plotId);
      lastActionMessage = 'Harvested $yieldQty units!';
      await load(playerId);
      return true;
    } catch (e) {
      errorMessage = _cleanMessage(e);
      await load(playerId);
      return false;
    }
  }

  String _cleanMessage(Object e) => e.toString().replaceFirst('FarmActionException: ', '');

  @override
  void dispose() {
    _tickTimer?.cancel();
    super.dispose();
  }
}
