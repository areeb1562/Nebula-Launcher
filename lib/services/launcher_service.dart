import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:url_launcher/url_launcher.dart';
import '../database/db_helper.dart';
import '../models/game.dart';

class LauncherService {
  static final LauncherService instance = LauncherService._init();
  Process? _activeProcess;
  bool _isRunning = false;
  Function(bool running)? _onStatusChanged;

  LauncherService._init();

  bool get isRunning => _isRunning;

  void setStatusChangedCallback(Function(bool running) callback) {
    _onStatusChanged = callback;
  }

  Future<void> launchGame(Game game, Map<String, String> settings) async {
    if (_isRunning) {
      throw Exception('A game is already running.');
    }

    final gameId = game.id;
    if (gameId != null) {
      // Increment play count and update last played in DB
      final updatedGame = game.copyWith(
        playCount: game.playCount + 1,
        lastPlayed: DateTime.now(),
      );
      await DatabaseHelper.instance.updateGame(updatedGame);
    }

    _isRunning = true;
    _onStatusChanged?.call(true);

    try {
      if (game.launchType == 'pc') {
        await _launchPC(game.executablePath);
      } else if (game.launchType == 'steam') {
        await _launchSteam(game.executablePath);
      } else if (game.launchType == 'epic') {
        await _launchEpic(game.executablePath);
      } else if (game.launchType == 'apk') {
        await _launchAPK(game.emulatorPath, game.packageName);
      } else if (game.launchType == 'emulator') {
        await _launchEmulator(game.emulatorPath, game.executablePath);
      } else {
        throw Exception('Unsupported launch type: ${game.launchType}');
      }
    } catch (e) {
      _isRunning = false;
      _onStatusChanged?.call(false);
      rethrow;
    }
  }

  Future<void> _launchPC(String executablePath) async {
    if (executablePath.isEmpty) {
      throw Exception('Executable path is empty.');
    }

    final workingDir = p.dirname(executablePath);

    // Start with admin permissions using PowerShell Start-Process -Verb RunAs
    // On Windows, running via PowerShell is needed to request admin elevation
    if (Platform.isWindows) {
      final proc = await Process.start(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          'Start-Process "$executablePath" -Verb RunAs -WorkingDirectory "$workingDir"'
        ],
        runInShell: true,
      );

      // PowerShell starts the process asynchronously and exits immediately.
      // So we wait a short time to simulate tracking or let powershell exit.
      _activeProcess = proc;
      proc.exitCode.then((_) {
        // Since Start-Process is async, powershell exits immediately.
        // We will simulate process completion after 5 seconds, or let the user manually restore.
        // In a real desktop app, we could poll for the process name, but this fallback is standard.
        Future.delayed(const Duration(seconds: 5), () {
          _activeProcess = null;
          _isRunning = false;
          _onStatusChanged?.call(false);
        });
      });
    } else {
      // Non-windows platform direct launch
      final proc = await Process.start(executablePath, [], workingDirectory: workingDir);
      _activeProcess = proc;
      proc.exitCode.then((code) {
        _activeProcess = null;
        _isRunning = false;
        _onStatusChanged?.call(false);
      });
    }
  }

  Future<void> _launchSteam(String appId) async {
    if (appId.isEmpty) {
      throw Exception('Steam App ID is empty.');
    }
    final steamUri = Uri.parse('steam://run/${appId.trim()}');
    if (await canLaunchUrl(steamUri)) {
      await launchUrl(steamUri);
    } else {
      throw Exception('Could not launch Steam. Ensure Steam is installed.');
    }

    // Since URIs open externally, we simulate process running for 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      _isRunning = false;
      _onStatusChanged?.call(false);
    });
  }

  Future<void> _launchEpic(String appId) async {
    if (appId.isEmpty) {
      throw Exception('Epic App ID is empty.');
    }
    final epicUri = Uri.parse(
        'com.epicgames.launcher://apps/${appId.trim()}?action=launch&silent=true');
    if (await canLaunchUrl(epicUri)) {
      await launchUrl(epicUri);
    } else {
      throw Exception('Could not launch Epic. Ensure Epic Games Launcher is installed.');
    }

    // Since URIs open externally, we simulate process running for 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      _isRunning = false;
      _onStatusChanged?.call(false);
    });
  }

  Future<void> _launchAPK(String emulatorPath, String packageName) async {
    if (emulatorPath.isEmpty || packageName.isEmpty) {
      throw Exception('Emulator path or Package name is empty.');
    }

    List<String> args = [];
    final lowerPath = emulatorPath.toLowerCase();
    if (lowerPath.contains('bluestacks') || lowerPath.contains('hd-player')) {
      args = ['-vmname', packageName];
    } else if (lowerPath.contains('ldplayer') || lowerPath.contains('dnplayer')) {
      args = ['packagename=$packageName'];
    } else if (lowerPath.contains('nox')) {
      args = ['-package:$packageName'];
    } else {
      args = [packageName];
    }

    if (Platform.isWindows) {
      final argumentsStr = args.map((a) => '"$a"').join(' ');
      final proc = await Process.start(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          'Start-Process "$emulatorPath" -ArgumentList $argumentsStr -Verb RunAs'
        ],
        runInShell: true,
      );
      _activeProcess = proc;
      proc.exitCode.then((_) {
        Future.delayed(const Duration(seconds: 5), () {
          _activeProcess = null;
          _isRunning = false;
          _onStatusChanged?.call(false);
        });
      });
    } else {
      final proc = await Process.start(emulatorPath, args);
      _activeProcess = proc;
      proc.exitCode.then((code) {
        _activeProcess = null;
        _isRunning = false;
        _onStatusChanged?.call(false);
      });
    }
  }

  Future<void> _launchEmulator(String emulatorPath, String romPath) async {
    if (emulatorPath.isEmpty || romPath.isEmpty) {
      throw Exception('Emulator path or ROM path is empty.');
    }

    if (Platform.isWindows) {
      final proc = await Process.start(
        'powershell',
        [
          '-NoProfile',
          '-NonInteractive',
          '-Command',
          'Start-Process "$emulatorPath" -ArgumentList "\\"$romPath\\"" -Verb RunAs'
        ],
        runInShell: true,
      );
      _activeProcess = proc;
      proc.exitCode.then((_) {
        Future.delayed(const Duration(seconds: 5), () {
          _activeProcess = null;
          _isRunning = false;
          _onStatusChanged?.call(false);
        });
      });
    } else {
      final proc = await Process.start(emulatorPath, [romPath]);
      _activeProcess = proc;
      proc.exitCode.then((code) {
        _activeProcess = null;
        _isRunning = false;
        _onStatusChanged?.call(false);
      });
    }
  }
}
