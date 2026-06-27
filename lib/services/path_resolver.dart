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
}
