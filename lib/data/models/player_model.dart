class Player {
  final int id;
  final String username;
  final String email;
  final String passwordHash;
  final DateTime createdAt;

  Player({
    required this.id,
    required this.username,
    required this.email,
    required this.passwordHash,
    required this.createdAt,
  });

  factory Player.fromMap(Map<String, Object?> map) {
    return Player(
      id: map['id'] as int,
      username: map['username'] as String,
      email: map['email'] as String,
      passwordHash: map['password_hash'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}

class PlayerProfile {
  final int playerId;
  final String displayName;
  final int avatarIndex;
  final int level;
  final int xp;
  final DateTime createdAt;

  PlayerProfile({
    required this.playerId,
    required this.displayName,
    required this.avatarIndex,
    required this.level,
    required this.xp,
    required this.createdAt,
  });

  factory PlayerProfile.fromMap(Map<String, Object?> map) {
    return PlayerProfile(
      playerId: map['player_id'] as int,
      displayName: map['display_name'] as String,
      avatarIndex: map['avatar_index'] as int,
      level: map['level'] as int,
      xp: map['xp'] as int,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  /// XP required to reach the next level. Simple, real progression curve.
  int get xpForNextLevel => level * 100;

  double get levelProgress => (xp % xpForNextLevel) / xpForNextLevel;
}
