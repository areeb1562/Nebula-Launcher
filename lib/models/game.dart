class Game {
  final int? id;
  final String name;
  final String developer;
  final String description;
  final String launchType; // 'pc', 'steam', 'epic', 'apk', 'emulator'
  final String executablePath;
  final String emulatorPath;
  final String packageName;
  final String backgroundImage;
  final String coverImage;
  final String cardImage;
  final String logoImage;
  final int playCount;
  final bool favorite;
  final DateTime? lastPlayed;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Game({
    this.id,
    required this.name,
    this.developer = '',
    this.description = '',
    this.launchType = 'pc',
    this.executablePath = '',
    this.emulatorPath = '',
    this.packageName = '',
    this.backgroundImage = '',
    this.coverImage = '',
    this.cardImage = '',
    this.logoImage = '',
    this.playCount = 0,
    this.favorite = false,
    this.lastPlayed,
    this.createdAt,
    this.updatedAt,
  });

  factory Game.fromMap(Map<String, dynamic> map) {
    return Game(
      id: map['id'] as int?,
      name: map['name'] as String? ?? '',
      developer: map['developer'] as String? ?? '',
      description: map['description'] as String? ?? '',
      launchType: map['launch_type'] as String? ?? 'pc',
      executablePath: map['executable_path'] as String? ?? '',
      emulatorPath: map['emulator_path'] as String? ?? '',
      packageName: map['package_name'] as String? ?? '',
      backgroundImage: map['background_image'] as String? ?? '',
      coverImage: map['cover_image'] as String? ?? '',
      cardImage: map['card_image'] as String? ?? '',
      logoImage: map['logo_image'] as String? ?? '',
      playCount: map['play_count'] as int? ?? 0,
      favorite: (map['favorite'] as int? ?? 0) == 1,
      lastPlayed: map['last_played'] != null
          ? DateTime.tryParse(map['last_played'] as String)
          : null,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'] as String)
          : null,
      updatedAt: map['updated_at'] != null
          ? DateTime.tryParse(map['updated_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'developer': developer,
      'description': description,
      'launch_type': launchType,
      'executable_path': executablePath,
      'emulator_path': emulatorPath,
      'package_name': packageName,
      'background_image': backgroundImage,
      'cover_image': coverImage,
      'card_image': cardImage,
      'logo_image': logoImage,
      'play_count': playCount,
      'favorite': favorite ? 1 : 0,
      'last_played': lastPlayed?.toIso8601String(),
      // database triggers/timestamps can handle created_at / updated_at
    };
  }

  Game copyWith({
    int? id,
    String? name,
    String? developer,
    String? description,
    String? launchType,
    String? executablePath,
    String? emulatorPath,
    String? packageName,
    String? backgroundImage,
    String? coverImage,
    String? cardImage,
    String? logoImage,
    int? playCount,
    bool? favorite,
    DateTime? lastPlayed,
  }) {
    return Game(
      id: id ?? this.id,
      name: name ?? this.name,
      developer: developer ?? this.developer,
      description: description ?? this.description,
      launchType: launchType ?? this.launchType,
      executablePath: executablePath ?? this.executablePath,
      emulatorPath: emulatorPath ?? this.emulatorPath,
      packageName: packageName ?? this.packageName,
      backgroundImage: backgroundImage ?? this.backgroundImage,
      coverImage: coverImage ?? this.coverImage,
      cardImage: cardImage ?? this.cardImage,
      logoImage: logoImage ?? this.logoImage,
      playCount: playCount ?? this.playCount,
      favorite: favorite ?? this.favorite,
      lastPlayed: lastPlayed ?? this.lastPlayed,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
