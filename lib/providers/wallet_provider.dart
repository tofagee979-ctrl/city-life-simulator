import 'package:flutter/foundation.dart';
import '../data/models/finance_models.dart';
import '../data/repositories/wallet_repository.dart';

class WalletProvider extends ChangeNotifier {
  final WalletRepository _walletRepository = WalletRepository();

  Wallet? wallet;
  BankAccount? bankAccount;
  List<MoneyTransaction> recentTransactions = [];
  bool isLoading = false;
  String? errorMessage;

  Future<void> load(int playerId) async {
    isLoading = true;
    notifyListeners();

    wallet = await _walletRepository.getWallet(playerId);
    bankAccount = await _walletRepository.getBankAccount(playerId);
    recentTransactions = await _walletRepository.getTransactions(playerId);

    isLoading = false;
    notifyListeners();
  }

  Future<bool> deposit(int playerId, double amount) => _run(playerId, () => _walletRepository.deposit(playerId, amount));

  Future<bool> withdraw(int playerId, double amount) => _run(playerId, () => _walletRepository.withdraw(playerId, amount));

  Future<bool> collectInterest(int playerId) => _run(playerId, () => _walletRepository.applyInterest(playerId));

  Future<bool> _run(int playerId, Future<void> Function() action) async {
    errorMessage = null;
    try {
      await action();
      await load(playerId);
      return true;
    } catch (e) {
      errorMessage = e.toString().replaceFirst('InsufficientFundsException: ', '');
      notifyListeners();
      return false;
    }
  }
}
