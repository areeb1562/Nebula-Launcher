// lib/providers/app_provider.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:win32_gamepad/win32_gamepad.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:http/http.dart' as http;
import '../database/db_helper.dart';
import '../models/game.dart';
import '../services/launcher_service.dart';
import '../services/path_resolver.dart';
import '../services/network_service.dart';

class AppProvider extends ChangeNotifier {
  // Core state
  List<Game> _games = [];
  Map<String, String> _settings = {};
  String _currentView = 'dashboard'; // dashboard or library
  bool _isGameRunning = false;
  String _runningGameName = '';
  Game? _selectedGameForEdit;
  int _selectedGameIdx = 0; // carousel index
  bool _isAddModalOpen = false;
  String _focusedElement = 'carousel'; // carousel, play-btn, info-btn
  int _focusedRowIdx = -1; // -1 = + Add Game row

  // Remote sync client state
  bool _isRemoteMode = false;
  String _remotePcIp = '';
  String _remotePin = '';
  bool _isConnected = false;
  Timer? _pollingTimer;

  bool get isRemoteMode => _isRemoteMode;
  String get remotePcIp => _remotePcIp;
  String get remotePin => _remotePin;
  bool get isConnected => _isConnected;

  // Profile drawer state
  bool _isProfileDrawerOpen = false;
  bool get isProfileDrawerOpen => _isProfileDrawerOpen;
  void setProfileDrawerOpen(bool open) {
    if (!open) {
      _playSound('back');
      FocusManager.instance.primaryFocus?.unfocus();
      Future.microtask(() {
        _isProfileDrawerOpen = false;
        notifyListeners();
      });
    } else {
      _playSound('select');
      _isProfileDrawerOpen = open;
      notifyListeners();
    }
  }

  // Getters for UI
  List<Game> get games => _games;
  Map<String, String> get settings => _settings;
  String get currentView => _currentView;
  bool get isGameRunning => _isGameRunning;
  String get runningGameName => _runningGameName;
  Game? get selectedGameForEdit => _selectedGameForEdit;
  int get selectedGameIdx => _selectedGameIdx;
  bool get isAddModalOpen => _isAddModalOpen;
  String get focusedElement => _focusedElement;
  int get focusedRowIdx => _focusedRowIdx;
  String get profileName => _settings['profile_name'] ?? 'PLAYER ONE';
  String get profileImage => _settings['profile_image'] ?? '';
  String get controllerStyle => _settings['controller_style'] ?? 'xbox';

  // Active input tracking (keyboard / xbox / playstation)
  String _activeInput = 'keyboard';
  String get activeInput => _activeInput;
  void setActiveInput(String source) {
    if (_activeInput != source) {
      _activeInput = source;
      notifyListeners();
    }
  }

  // Gamepad handling
  bool _isGamepadConnected = false;
  bool get isGamepadConnected => _isGamepadConnected;
  Gamepad? _gamepad;
  final Map<String, bool> _prevGamepadButtons = {};
  bool _gamepadAxisPressedX = false;
  bool _gamepadAxisPressedY = false;

  // Gamepad holding/repeat state
  String? _gamepadHoldDirection;
  int _gamepadRepeatTimer = 0;
  bool _gamepadFirstRepeat = true;

  AppProvider() {
    _init();
  }

  // ---------------------------------------------------------------------
  // Initialization & data loading
  // ---------------------------------------------------------------------
  Future<void> _init() async {
    // 1. Fetch local settings first to check if remote mode is enabled
    try {
      _settings = await DatabaseHelper.instance.getSettings();
    } catch (_) {}

    _isRemoteMode = _settings['remote_mode'] == 'true';
    _remotePcIp = _settings['remote_pc_ip'] ?? '';
    _remotePin = _settings['remote_pin'] ?? '';

    if (_isRemoteMode && _remotePcIp.isNotEmpty && _remotePin.isNotEmpty) {
      _startStatusPolling();
    }

    // 2. Fetch games and sync profile settings
    await fetchGames();
    await fetchSettings();
    
    // Apply startup fullscreen setting
    final isFullscreen = _settings['fullscreen_mode'] == 'true';
    try {
      const platform = MethodChannel('com.nebula.launcher/window');
      await platform.invokeMethod('setFullscreen', isFullscreen);
    } catch (e) {
      debugPrint('Failed to set fullscreen on startup: $e');
    }

    // 3. Start local background HTTP server automatically on PC
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      await NetworkService.startServer();
    }

    // Launcher status callback
    LauncherService.instance.setStatusChangedCallback((running) {
      _isGameRunning = running;
      if (!running) {
        _runningGameName = '';
        fetchGames();
      }
      notifyListeners();
    });
    // Start gamepad polling on Windows
    if (Platform.isWindows) {
      _startGamepadPolling();
    }
  }

  Future<void> fetchGames() async {
    try {
      if (_isRemoteMode && _remotePcIp.isNotEmpty) {
        final uri = Uri.http('$_remotePcIp:2323', '/api/games', {'pin': _remotePin});
        final response = await http.get(uri).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final List<dynamic> list = jsonDecode(response.body);
          _games = list.map((map) => Game.fromMap(map)).toList();
          _isConnected = true;
        } else {
          _isConnected = false;
        }
      } else {
        _games = await DatabaseHelper.instance.getGames();
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching games: $e');
      if (_isRemoteMode) {
        _isConnected = false;
        notifyListeners();
      }
    }
  }

  Future<void> fetchSettings() async {
    try {
      _settings = await DatabaseHelper.instance.getSettings();
      if (_isRemoteMode && _remotePcIp.isNotEmpty) {
        final uri = Uri.http('$_remotePcIp:2323', '/api/status', {'pin': _remotePin});
        final response = await http.get(uri).timeout(const Duration(seconds: 4));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          _settings['profile_name'] = data['profile_name'] ?? 'PLAYER ONE';
          _settings['profile_image'] = data['profile_image'] ?? 'assets/logos/logo.png';
          _isGameRunning = data['is_game_running'] ?? false;
          _isConnected = true;
        } else {
          _isConnected = false;
        }
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching settings: $e');
      if (_isRemoteMode) {
        _isConnected = false;
        notifyListeners();
      }
    }
  }

  // ---------------------------------------------------------------------
  // UI state setters
  // ---------------------------------------------------------------------
  void setView(String view) {
    if (view == 'dashboard' || view == 'library') {
      _currentView = view;
      notifyListeners();
    }
  }

  void setSelectedGameIdx(int index) {
    if (index >= 0 && index < _games.length) {
      if (_selectedGameIdx != index) {
        _selectedGameIdx = index;
        notifyListeners();
        _playSound('navigate');
      }
    }
  }

  void setSelectedGameForEdit(Game? game) {
    if (game == null) {
      _playSound('back');
      FocusManager.instance.primaryFocus?.unfocus();
      Future.microtask(() {
        _selectedGameForEdit = null;
        notifyListeners();
      });
    } else {
      _playSound('select');
      _selectedGameForEdit = game;
      notifyListeners();
    }
  }

  void setAddModalOpen(bool open) {
    if (!open) {
      _playSound('back');
      FocusManager.instance.primaryFocus?.unfocus();
      Future.microtask(() {
        _isAddModalOpen = false;
        notifyListeners();
      });
    } else {
      _playSound('select');
      _isAddModalOpen = open;
      notifyListeners();
    }
  }

  void setFocusedElement(String element) {
    _focusedElement = element;
    notifyListeners();
  }

  void setFocusedRowIdx(int idx) {
    _focusedRowIdx = idx;
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Game CRUD operations
  // ---------------------------------------------------------------------
  Future<void> addGame(Game game) async {
    try {
      await DatabaseHelper.instance.insertGame(game);
      await fetchGames();
    } catch (e) {
      debugPrint('Error adding game: $e');
    }
  }

  Future<void> updateGame(Game game) async {
    try {
      await DatabaseHelper.instance.updateGame(game);
      await fetchGames();
      if (_selectedGameForEdit?.id == game.id) {
        _selectedGameForEdit = game;
      }
    } catch (e) {
      debugPrint('Error updating game: $e');
    }
  }

  Future<void> deleteGame(int id) async {
    try {
      await DatabaseHelper.instance.deleteGame(id);
      await fetchGames();
      if (_selectedGameForEdit?.id == id) {
        _selectedGameForEdit = null;
      }
      if (_selectedGameIdx >= _games.length) {
        _selectedGameIdx = _games.isNotEmpty ? _games.length - 1 : 0;
      }
    } catch (e) {
      debugPrint('Error deleting game: $e');
    }
  }

  Future<void> reorderGames(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _games.length) return;
    if (newIndex < 0 || newIndex >= _games.length) return;
    final game = _games.removeAt(oldIndex);
    _games.insert(newIndex, game);
    // Persist order later if needed.
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Settings & assets
  // ---------------------------------------------------------------------
  Future<void> updateSetting(String key, String value) async {
    try {
      await DatabaseHelper.instance.saveSetting(key, value);
      _settings[key] = value;
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating setting: $e');
    }
  }

  Future<int> cleanupOrphanImages() async {
    // Automatic image cleanup disabled to prevent losing user added game images
    return 0;
  }

  // ---------------------------------------------------------------------
  // Game launching
  // ---------------------------------------------------------------------
  Future<void> playGame(Game game) async {
    if (_isGameRunning) return;
    // If remote mode is enabled but no IP is configured, abort only on non-desktop platforms.
    if (_isRemoteMode && _remotePcIp.isEmpty && !(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      debugPrint('Remote mode enabled but IP missing');
      _isGameRunning = false;
      _runningGameName = '';
      notifyListeners();
      throw Exception('Remote mode enabled but IP missing');
    }
    _playSound('select');
    _runningGameName = game.name;
    _isGameRunning = true;
    notifyListeners();
    try {
      if (_isRemoteMode && _remotePcIp.isNotEmpty && !(Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
        final uri = Uri.http('$_remotePcIp:2323', '/api/launch');
        final response = await http.post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'X-PIN': _remotePin,
          },
          body: jsonEncode({'id': game.id, 'pin': _remotePin}),
        ).timeout(const Duration(seconds: 4));
        
        if (response.statusCode != 200) {
          final errBody = jsonDecode(response.body);
          throw Exception(errBody['error'] ?? 'Server error');
        }
      } else {
        await LauncherService.instance.launchGame(game, _settings);
      }
    } catch (e) {
      debugPrint('Failed to launch game: $e');
      _isGameRunning = false;
      _runningGameName = '';
      notifyListeners();
      // Swallow error to prevent UI crash
    }
  }

  // ---------------------------------------------------------------------
  // Navigation & selection (keyboard / gamepad)
  // ---------------------------------------------------------------------
  void handleNavigate(String direction) {
    if (_isAddModalOpen || _selectedGameForEdit != null) return;
    bool navigated = false;
    if (_currentView == 'dashboard') {
      if (_focusedElement == 'carousel') {
        if (direction == 'left' && _selectedGameIdx > 0) {
          _selectedGameIdx--;
          navigated = true;
        } else if (direction == 'right' && _selectedGameIdx < _games.length - 1) {
          _selectedGameIdx++;
          navigated = true;
        } else if (direction == 'up') {
          _focusedElement = 'play-btn';
          navigated = true;
        }
      } else if (_focusedElement == 'play-btn') {
        if (direction == 'right') {
          _focusedElement = 'info-btn';
          navigated = true;
        } else if (direction == 'down') {
          _focusedElement = 'carousel';
          navigated = true;
        }
      } else if (_focusedElement == 'info-btn') {
        if (direction == 'left') {
          _focusedElement = 'play-btn';
          navigated = true;
        } else if (direction == 'down') {
          _focusedElement = 'carousel';
          navigated = true;
        }
      }
    } else if (_currentView == 'library') {
      if (direction == 'down' && _focusedRowIdx < _games.length - 1) {
        _focusedRowIdx++;
        navigated = true;
      } else if (direction == 'up' && _focusedRowIdx > -1) {
        _focusedRowIdx--;
        navigated = true;
      }
    }

    if (navigated) {
      notifyListeners();
      _playSound('navigate');
    }
  }

  void handleSelect() {
    if (_isAddModalOpen) return;
    if (_currentView == 'dashboard') {
      if (_focusedElement == 'carousel') {
        _focusedElement = 'play-btn';
        notifyListeners();
        _playSound('select');
      } else if (_focusedElement == 'play-btn') {
        if (_games.isNotEmpty && _selectedGameIdx < _games.length) {
          playGame(_games[_selectedGameIdx]);
        }
      } else if (_focusedElement == 'info-btn') {
        if (_games.isNotEmpty && _selectedGameIdx < _games.length) {
          setSelectedGameForEdit(_games[_selectedGameIdx]);
        }
      }
    } else if (_currentView == 'library') {
      if (_focusedRowIdx == -1) {
        setAddModalOpen(true);
      } else if (_games.isNotEmpty && _focusedRowIdx < _games.length) {
        setSelectedGameForEdit(_games[_focusedRowIdx]);
      }
    }
  }

  void handleBack() {
    if (_isProfileDrawerOpen) {
      setProfileDrawerOpen(false);
    } else if (_isAddModalOpen) {
      setAddModalOpen(false);
    } else if (_selectedGameForEdit != null) {
      setSelectedGameForEdit(null);
    } else if (_currentView == 'library') {
      _playSound('back');
      _currentView = 'dashboard';
      _focusedRowIdx = -1;
      _focusedElement = 'carousel';
      notifyListeners();
    }
  }

  void handleMenu() {
    if (_isAddModalOpen || _selectedGameForEdit != null) return;
    _playSound('select');
    _currentView = _currentView == 'dashboard' ? 'library' : 'dashboard';
    _focusedRowIdx = -1;
    if (_currentView == 'dashboard') {
      _focusedElement = 'carousel';
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------------
  // Gamepad polling
  // ---------------------------------------------------------------------
  void _startGamepadPolling() {
    _gamepad = Gamepad(0);
    Timer.periodic(const Duration(milliseconds: 16), (timer) {
      if (_isGameRunning) return;
      try {
        _gamepad!.updateState();
        final connected = _gamepad!.isConnected;
        if (connected != _isGamepadConnected) {
          _isGamepadConnected = connected;
          notifyListeners();
        }
        if (!connected) return;
        final state = _gamepad!.state;

        // Navigation repeat detection
        String? heldDir;
        if (state.dpadUp) heldDir = 'up';
        else if (state.dpadDown) heldDir = 'down';
        else if (state.dpadLeft) heldDir = 'left';
        else if (state.dpadRight) heldDir = 'right';

        const int deadzone = 15000;
        if (heldDir == null) {
          if (state.leftThumbstickX.abs() > deadzone) {
            heldDir = state.leftThumbstickX > 0 ? 'right' : 'left';
          } else if (state.leftThumbstickY.abs() > deadzone) {
            heldDir = state.leftThumbstickY > 0 ? 'up' : 'down';
          }
        }

        if (heldDir != null) {
          if (heldDir != _gamepadHoldDirection) {
            _gamepadHoldDirection = heldDir;
            _gamepadFirstRepeat = true;
            _gamepadRepeatTimer = 0;
            setActiveInput(controllerStyle);
            handleNavigate(heldDir);
          } else {
            _gamepadRepeatTimer += 16;
            final threshold = _gamepadFirstRepeat ? 350 : 120;
            if (_gamepadRepeatTimer >= threshold) {
              _gamepadRepeatTimer = 0;
              _gamepadFirstRepeat = false;
              setActiveInput(controllerStyle);
              handleNavigate(heldDir);
            }
          }
        } else {
          _gamepadHoldDirection = null;
          _gamepadFirstRepeat = true;
          _gamepadRepeatTimer = 0;
        }

        // Buttons
        if (state.buttonA && !(_prevGamepadButtons['buttonA'] ?? false)) {
          setActiveInput(controllerStyle);
          handleSelect();
        }
        if (state.buttonB && !(_prevGamepadButtons['buttonB'] ?? false)) {
          setActiveInput(controllerStyle);
          handleBack();
        }
        if (state.buttonStart && !(_prevGamepadButtons['buttonStart'] ?? false)) {
          setActiveInput(controllerStyle);
          handleMenu();
        }
        // Save button states for debounce
        _prevGamepadButtons['buttonA'] = state.buttonA;
        _prevGamepadButtons['buttonB'] = state.buttonB;
        _prevGamepadButtons['buttonStart'] = state.buttonStart;
      } catch (_) {
        // ignore polling errors
      }
    });
  }

  void playSound(String name) {
    _playSound(name);
  }

  void _playSound(String name) {
    debugPrint('[Dart] _playSound called for: $name');
    try {
      const platform = MethodChannel('com.nebula.launcher/window');
      platform.invokeMethod('playSound', name).then((_) {
        debugPrint('[Dart] MethodChannel playSound success for: $name');
      }).catchError((err) {
        debugPrint('[Dart] MethodChannel playSound error for: $name: $err');
      });
    } catch (e) {
      debugPrint('[Dart] Failed to invoke playSound method: $e');
    }
  }

  void _startStatusPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      if (!_isRemoteMode || _remotePcIp.isEmpty) {
        timer.cancel();
        return;
      }
      try {
        final uri = Uri.http('$_remotePcIp:2323', '/api/status', {'pin': _remotePin});
        final response = await http.get(uri).timeout(const Duration(seconds: 2));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final bool wasRunning = _isGameRunning;
          _isGameRunning = data['is_game_running'] ?? false;
          
          if (!_isConnected || wasRunning != _isGameRunning) {
            _isConnected = true;
            notifyListeners();
          }
        } else {
          if (_isConnected) {
            _isConnected = false;
            notifyListeners();
          }
        }
      } catch (_) {
        if (_isConnected) {
          _isConnected = false;
          notifyListeners();
        }
      }
    });
  }

  Future<void> connectToPC(String ip, String pin) async {
    final cleanIp = ip.trim();
    final cleanPin = pin.trim();
    if (cleanIp.isEmpty || cleanPin.isEmpty) {
      throw Exception('IP Address and PIN cannot be empty.');
    }

    try {
      final uri = Uri.http('$cleanIp:2323', '/api/status', {'pin': cleanPin});
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      
      if (response.statusCode == 200) {
        _isRemoteMode = true;
        _remotePcIp = cleanIp;
        _remotePin = cleanPin;
        _isConnected = true;

        await DatabaseHelper.instance.saveSetting('remote_mode', 'true');
        await DatabaseHelper.instance.saveSetting('remote_pc_ip', cleanIp);
        await DatabaseHelper.instance.saveSetting('remote_pin', cleanPin);

        await fetchGames();
        await fetchSettings();
        _startStatusPolling();
      } else if (response.statusCode == 401) {
        throw Exception('Unauthorized: Invalid PIN.');
      } else {
        throw Exception('Server returned status code ${response.statusCode}.');
      }
    } catch (e) {
      debugPrint('Failed to connect to PC: $e');
      rethrow;
    }
  }

  Future<void> disconnectFromPC() async {
    _isRemoteMode = false;
    _remotePcIp = '';
    _remotePin = '';
    _isConnected = false;
    _pollingTimer?.cancel();

    await DatabaseHelper.instance.saveSetting('remote_mode', 'false');
    await DatabaseHelper.instance.saveSetting('remote_pc_ip', '');
    await DatabaseHelper.instance.saveSetting('remote_pin', '');

    await fetchSettings();
    await fetchGames();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      NetworkService.stopServer();
    }
    super.dispose();
  }
}
