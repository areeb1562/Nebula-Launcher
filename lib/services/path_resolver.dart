import 'dart:io';
import 'package:path/path.dart' as p;

class PathResolver {
  static String appSupportDir = '';

  /// Resolves any database path starting with 'launcher_assets/' to a File next to the running executable.
  /// Falls back to returning a File pointing to the raw/absolute path.
  static File resolve(String path) {
    if (path.startsWith('launcher_assets/')) {
      if (appSupportDir.isNotEmpty) {
        final appSupportPath = p.join(appSupportDir, path.replaceFirst('launcher_assets/', 'assets/'));
        final appSupportFile = File(p.normalize(appSupportPath));
        if (appSupportFile.existsSync()) {
          return appSupportFile;
        }
      }
      final exeDir = p.dirname(Platform.resolvedExecutable);
      final relativePath = path.replaceFirst('launcher_assets/', 'assets/');
      return File(p.normalize(p.join(exeDir, relativePath)));
    }
    return File(p.normalize(path));
  }

  /// Locates the local Steam installation path, library paths, and reads the game's
  /// manifest VDF file to retrieve its native last played Unix timestamp.
  static Future<DateTime?> getSteamLastPlayed(String appId) async {
    try {
      final steamPath = await _findSteamPath();
      if (steamPath == null) return null;

      final libraries = await _getSteamLibraryPaths(steamPath);
      for (final lib in libraries) {
        final acfFile = File(p.join(lib, 'steamapps', 'appmanifest_$appId.acf'));
        if (await acfFile.exists()) {
          final content = await acfFile.readAsString();
          final match = RegExp(r'"LastPlayed"\s+"(\d+)"', caseSensitive: false).firstMatch(content);
          if (match != null) {
            final timestampStr = match.group(1);
            if (timestampStr != null) {
              final seconds = int.tryParse(timestampStr);
              if (seconds != null && seconds > 0) {
                return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
              }
            }
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<String?> _findSteamPath() async {
    if (Platform.isWindows) {
      try {
        final result = await Process.run('reg', ['query', 'HKCU\\Software\\Valve\\Steam', '/v', 'SteamPath']);
        if (result.exitCode == 0) {
          final output = result.stdout.toString();
          final regSzIndex = output.indexOf('REG_SZ');
          if (regSzIndex != -1) {
            final path = output.substring(regSzIndex + 6).trim();
            if (Directory(path).existsSync()) {
              return path;
            }
          }
        }
      } catch (_) {}

      // Fallbacks
      const defaults = [
        r'C:\Program Files (x86)\Steam',
        r'C:\Program Files\Steam',
      ];
      for (final path in defaults) {
        if (Directory(path).existsSync()) {
          return path;
        }
      }
    } else if (Platform.isMacOS) {
      final home = Platform.environment['HOME'] ?? '';
      final path = p.join(home, 'Library', 'Application Support', 'Steam');
      if (Directory(path).existsSync()) return path;
    } else if (Platform.isLinux) {
      final home = Platform.environment['HOME'] ?? '';
      final paths = [
        p.join(home, '.local', 'share', 'Steam'),
        p.join(home, '.steam', 'steam'),
      ];
      for (final path in paths) {
        if (Directory(path).existsSync()) return path;
      }
    }
    return null;
  }

  static Future<List<String>> _getSteamLibraryPaths(String steamPath) async {
    final List<String> paths = [steamPath];
    final vdfFile = File(p.join(steamPath, 'steamapps', 'libraryfolders.vdf'));
    if (await vdfFile.exists()) {
      try {
        final content = await vdfFile.readAsString();
        final regExp = RegExp(r'"path"\s+"([^"]+)"');
        for (final match in regExp.allMatches(content)) {
          final libraryPath = match.group(1);
          if (libraryPath != null) {
            final normalized = libraryPath.replaceAll(r'\\', r'\');
            if (Directory(normalized).existsSync()) {
              paths.add(normalized);
            }
          }
        }
      } catch (_) {}
    }
    return paths.toSet().toList();
  }
}
