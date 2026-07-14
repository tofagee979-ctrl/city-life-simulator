import 'package:flutter/foundation.dart';
import '../data/models/farm_models.dart';
import '../data/repositories/market_repository.dart';

class MarketProvider extends ChangeNotifier {
  final MarketRepository _marketRepository = MarketRepository();

  List<MarketPrice> prices = [];
  bool isLoading = false;
  String? errorMessage;
  String? lastActionMessage;

  Future<void> load() async {
    isLoading = true;
    notifyListeners();

    await _marketRepository.recoverPricesOverTime();
    prices = await _marketRepository.getMarketPrices();

    isLoading = false;
    notifyListeners();
  }

  Future<bool> sell({
    required int playerId,
    required int itemId,
    required String itemName,
    required int quantity,
  }) async {
    errorMessage = null;
    try {
      final total = await _marketRepository.sellToMandi(
        playerId: playerId,
        itemId: itemId,
        itemName: itemName,
        quantity: quantity,
      );
      lastActionMessage = 'Sold $quantity x $itemName for \$${total.toStringAsFixed(2)}.';
      await load();
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('MarketActionException: ', '');
      notifyListeners();
      return false;
    }
  }
}
