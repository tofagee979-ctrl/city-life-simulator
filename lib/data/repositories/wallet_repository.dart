import '../../core/database/database_helper.dart';
import '../models/finance_models.dart';

class InsufficientFundsException implements Exception {
  final String message;
  InsufficientFundsException(this.message);
  @override
  String toString() => message;
}

/// Handles all money movement: wallet cash, bank balance, deposits,
/// withdrawals, transfers, and interest. Every mutation writes a row to
/// `transactions` so the Reports screen (Phase 2) has a real audit trail.
class WalletRepository {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  Future<Wallet> getWallet(int playerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query('wallet', where: 'player_id = ?', whereArgs: [playerId]);
    return Wallet.fromMap(rows.first);
  }

  Future<BankAccount> getBankAccount(int playerId) async {
    final db = await _dbHelper.database;
    final rows = await db.query('bank_accounts', where: 'player_id = ?', whereArgs: [playerId]);
    return BankAccount.fromMap(rows.first);
  }

  Future<List<MoneyTransaction>> getTransactions(int playerId, {int limit = 50}) async {
    final db = await _dbHelper.database;
    final rows = await db.query(
      'transactions',
      where: 'player_id = ?',
      whereArgs: [playerId],
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows.map(MoneyTransaction.fromMap).toList();
  }

  Future<void> _logTransaction({
    required int playerId,
    required TransactionType type,
    required String category,
    required double amount,
    required double balanceAfter,
    required String source,
    required String description,
  }) async {
    final db = await _dbHelper.database;
    await db.insert('transactions', {
      'player_id': playerId,
      'type': type == TransactionType.credit ? 'credit' : 'debit',
      'category': category,
      'amount': amount,
      'balance_after': balanceAfter,
      'source': source,
      'description': description,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  /// Adds money to the wallet (e.g. a farm/mandi sale, salary, etc).
  Future<Wallet> creditWallet(int playerId, double amount, {
    required String category,
    required String description,
  }) async {
    final db = await _dbHelper.database;
    final wallet = await getWallet(playerId);
    final newBalance = wallet.cashBalance + amount;
    final now = DateTime.now().toIso8601String();

    await db.update(
      'wallet',
      {'cash_balance': newBalance, 'updated_at': now},
      where: 'player_id = ?',
      whereArgs: [playerId],
    );

    await _logTransaction(
      playerId: playerId,
      type: TransactionType.credit,
      category: category,
      amount: amount,
      balanceAfter: newBalance,
      source: 'wallet',
      description: description,
    );

    return getWallet(playerId);
  }

  /// Removes money from the wallet (e.g. buying seeds). Throws
  /// [InsufficientFundsException] if the player can't afford it.
  Future<Wallet> debitWallet(int playerId, double amount, {
    required String category,
    required String description,
  }) async {
    final db = await _dbHelper.database;
    final wallet = await getWallet(playerId);

    if (wallet.cashBalance < amount) {
      throw InsufficientFundsException(
        'Not enough cash. Need \$${amount.toStringAsFixed(2)}, have \$${wallet.cashBalance.toStringAsFixed(2)}.',
      );
    }

    final newBalance = wallet.cashBalance - amount;
    final now = DateTime.now().toIso8601String();

    await db.update(
      'wallet',
      {'cash_balance': newBalance, 'updated_at': now},
      where: 'player_id = ?',
      whereArgs: [playerId],
    );

    await _logTransaction(
      playerId: playerId,
      type: TransactionType.debit,
      category: category,
      amount: amount,
      balanceAfter: newBalance,
      source: 'wallet',
      description: description,
    );

    return getWallet(playerId);
  }

  Future<BankAccount> deposit(int playerId, double amount) async {
    final db = await _dbHelper.database;
    final wallet = await debitWallet(
      playerId,
      amount,
      category: 'bank_deposit',
      description: 'Deposit to bank account',
    );
    final account = await getBankAccount(playerId);
    final newBalance = account.balance + amount;
    final now = DateTime.now().toIso8601String();

    await db.update(
      'bank_accounts',
      {'balance': newBalance, 'updated_at': now},
      where: 'player_id = ?',
      whereArgs: [playerId],
    );

    await _logTransaction(
      playerId: playerId,
      type: TransactionType.credit,
      category: 'bank_deposit',
      amount: amount,
      balanceAfter: newBalance,
      source: 'bank',
      description: 'Deposit from wallet (wallet now \$${wallet.cashBalance.toStringAsFixed(2)})',
    );

    return getBankAccount(playerId);
  }

  Future<BankAccount> withdraw(int playerId, double amount) async {
    final db = await _dbHelper.database;
    final account = await getBankAccount(playerId);

    if (account.balance < amount) {
      throw InsufficientFundsException(
        'Not enough bank balance. Need \$${amount.toStringAsFixed(2)}, have \$${account.balance.toStringAsFixed(2)}.',
      );
    }

    final newBalance = account.balance - amount;
    final now = DateTime.now().toIso8601String();

    await db.update(
      'bank_accounts',
      {'balance': newBalance, 'updated_at': now},
      where: 'player_id = ?',
      whereArgs: [playerId],
    );

    await _logTransaction(
      playerId: playerId,
      type: TransactionType.debit,
      category: 'bank_withdraw',
      amount: amount,
      balanceAfter: newBalance,
      source: 'bank',
      description: 'Withdrawal to wallet',
    );

    await creditWallet(
      playerId,
      amount,
      category: 'bank_withdraw',
      description: 'Withdrawal from bank account',
    );

    return getBankAccount(playerId);
  }

  /// Applies simple interest to the bank balance. Intended to be called
  /// once per in-game day by a scheduler in a later phase; safe to call
  /// manually for now (e.g. a "Collect Interest" button).
  Future<BankAccount> applyInterest(int playerId) async {
    final db = await _dbHelper.database;
    final account = await getBankAccount(playerId);
    final interest = account.balance * account.interestRate;
    final newBalance = account.balance + interest;
    final now = DateTime.now().toIso8601String();

    await db.update(
      'bank_accounts',
      {'balance': newBalance, 'updated_at': now},
      where: 'player_id = ?',
      whereArgs: [playerId],
    );

    await _logTransaction(
      playerId: playerId,
      type: TransactionType.credit,
      category: 'interest',
      amount: interest,
      balanceAfter: newBalance,
      source: 'bank',
      description: 'Interest at ${(account.interestRate * 100).toStringAsFixed(1)}%',
    );

    return getBankAccount(playerId);
  }
}
