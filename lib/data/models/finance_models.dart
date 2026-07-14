class Wallet {
  final int playerId;
  final double cashBalance;
  final DateTime updatedAt;

  Wallet({
    required this.playerId,
    required this.cashBalance,
    required this.updatedAt,
  });

  factory Wallet.fromMap(Map<String, Object?> map) {
    return Wallet(
      playerId: map['player_id'] as int,
      cashBalance: (map['cash_balance'] as num).toDouble(),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

class BankAccount {
  final int playerId;
  final String accountNumber;
  final double balance;
  final double interestRate;
  final DateTime updatedAt;

  BankAccount({
    required this.playerId,
    required this.accountNumber,
    required this.balance,
    required this.interestRate,
    required this.updatedAt,
  });

  factory BankAccount.fromMap(Map<String, Object?> map) {
    return BankAccount(
      playerId: map['player_id'] as int,
      accountNumber: map['account_number'] as String,
      balance: (map['balance'] as num).toDouble(),
      interestRate: (map['interest_rate'] as num).toDouble(),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}

enum TransactionType { credit, debit }

class MoneyTransaction {
  final int id;
  final int playerId;
  final TransactionType type;
  final String category;
  final double amount;
  final double balanceAfter;
  final String source; // wallet | bank
  final String description;
  final DateTime createdAt;

  MoneyTransaction({
    required this.id,
    required this.playerId,
    required this.type,
    required this.category,
    required this.amount,
    required this.balanceAfter,
    required this.source,
    required this.description,
    required this.createdAt,
  });

  factory MoneyTransaction.fromMap(Map<String, Object?> map) {
    return MoneyTransaction(
      id: map['id'] as int,
      playerId: map['player_id'] as int,
      type: (map['type'] as String) == 'credit'
          ? TransactionType.credit
          : TransactionType.debit,
      category: map['category'] as String,
      amount: (map['amount'] as num).toDouble(),
      balanceAfter: (map['balance_after'] as num).toDouble(),
      source: map['source'] as String,
      description: map['description'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
