import 'dart:io';
import 'dart:math';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/game.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('nebula_launcher.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbDirectory = await getApplicationSupportDirectory();
    final dbPath = p.join(dbDirectory.path, filePath);

    final db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: _createDB,
      ),
    );

    // Ensure the demo data wipe flag exists without deleting existing games.
    // If the flag is missing, insert it. This preserves any user‑added games.
    try {
      final List<Map<String, dynamic>> existing = await db.query(
        'settings',
        where: 'setting_key = ?',
        whereArgs: ['demo_data_wiped'],
      );
      if (existing.isEmpty) {
        // Insert the flag but do NOT delete any rows from the games table.
        await db.insert('settings', {
          'setting_key': 'demo_data_wiped',
          'setting_value': 'true',
        });
      }
    } catch (e) {
      // If the settings table is missing or corrupted, recreate the schema.
      await db.execute('DROP TABLE IF EXISTS games');
      await db.execute('DROP TABLE IF EXISTS settings');
      await _createDB(db, 1);
    }

    // Migration to set default fullscreen mode to true on existing installations
    try {
      final List<Map<String, dynamic>> existing = await db.query(
        'settings',
        where: 'setting_key = ?',
        whereArgs: ['fullscreen_default_updated'],
      );
      if (existing.isEmpty) {
        await db.insert('settings', {
          'setting_key': 'fullscreen_mode',
          'setting_value': 'true',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await db.insert('settings', {
          'setting_key': 'fullscreen_default_updated',
          'setting_value': 'true',
        });
      }
    } catch (e) {
      // Ignore migration errors or table missing errors
    }

    // Migration to set a default connection PIN if not present
    try {
      final List<Map<String, dynamic>> existing = await db.query(
        'settings',
        where: 'setting_key = ?',
        whereArgs: ['remote_pin'],
      );
      if (existing.isEmpty) {
        final pin = (Random().nextInt(9000) + 1000).toString();
        await db.insert('settings', {
          'setting_key': 'remote_pin',
          'setting_value': pin,
        });
      }
    } catch (_) {
      // Ignore errors
    }

    return db;
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE games (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        developer TEXT,
        description TEXT,
        launch_type TEXT DEFAULT 'pc',
        executable_path TEXT,
        emulator_path TEXT,
        package_name TEXT,
        background_image TEXT,
        cover_image TEXT,
        card_image TEXT,
        logo_image TEXT,
        play_count INTEGER DEFAULT 0,
        favorite INTEGER DEFAULT 0,
        last_played TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        setting_key TEXT PRIMARY KEY,
        setting_value TEXT
      )
    ''');

    await _seedDatabase(db);
  }

  Future<void> _seedDatabase(Database db) async {
    final defaultSettings = {
      'theme': 'dark',
      'controller_enabled': 'true',
      'close_on_launch': 'false',
      'minimize_on_launch': 'true',
      'fullscreen_mode': 'true',
      'profile_name': 'PLAYER ONE',
      'profile_image': 'assets/logos/logo.png',
      'demo_data_wiped': 'true',
    };

    for (var entry in defaultSettings.entries) {
      await db.insert('settings', {
        'setting_key': entry.key,
        'setting_value': entry.value,
      });
    }
  }

  Future<List<Game>> getGames() async {
    final db = await database;
    final maps = await db.query('games', orderBy: 'id ASC');
    return maps.map((map) => Game.fromMap(map)).toList();
  }

  Future<int> insertGame(Game game) async {
    final db = await database;
    return await db.insert('games', game.toMap());
  }

  Future<int> updateGame(Game game) async {
    final db = await database;
    return await db.update(
      'games',
      game.toMap(),
      where: 'id = ?',
      whereArgs: [game.id],
    );
  }

  Future<int> deleteGame(int id) async {
    final db = await database;
    return await db.delete(
      'games',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Map<String, String>> getSettings() async {
    final db = await database;
    final maps = await db.query('settings');
    final Map<String, String> settings = {};
    for (var row in maps) {
      final key = row['setting_key'] as String;
      final val = row['setting_value'] as String? ?? '';
      settings[key] = val;
    }
    return settings;
  }

  Future<void> saveSetting(String key, String value) async {
    final db = await database;
    await db.insert(
      'settings',
      {'setting_key': key, 'setting_value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
