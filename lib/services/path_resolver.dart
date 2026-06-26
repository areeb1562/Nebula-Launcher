import 'dart:io';
import 'package:path/path.dart' as p;

class PathResolver {
  /// Resolves any database path starting with 'launcher_assets/' to a File next to the running executable.
  /// Falls back to returning a File pointing to the raw/absolute path.
  static File resolve(String path) {
    if (path.startsWith('launcher_assets/')) {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      final relativePath = path.replaceFirst('launcher_assets/', 'assets/');
      return File(p.normalize(p.join(exeDir, relativePath)));
    }
    return File(p.normalize(path));
  }
}
