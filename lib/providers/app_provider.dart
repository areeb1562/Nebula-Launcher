// lib/providers/app_provider.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:win32_gamepad/win32_gamepad.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import '../database/db_helper.dart';
import '../models/game.dart';
import '../services/launcher_service.dart';
import '../services/path_resolver.dart';

class AppProvider extends ChangeNotifier with WidgetsBindingObserver {
  // Core state
  bool _isAppActive = true;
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
  DateTime? _lastNavigateTime;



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
    WidgetsBinding.instance.addObserver(this);
    // 1. Fetch local settings
    try {
      _settings = await DatabaseHelper.instance.getSettings();
    } catch (_) {}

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
      final gamesList = await DatabaseHelper.instance.getGames();
      if (_settings.isEmpty) {
        _settings = await DatabaseHelper.instance.getSettings();
      }
      final orderStr = _settings['games_order'] ?? '';
      if (orderStr.isNotEmpty) {
        final orderList = orderStr
            .split(',')
            .map((id) => int.tryParse(id))
            .whereType<int>()
            .toList();
        final orderMap = {for (int i = 0; i < orderList.length; i++) orderList[i]: i};
        gamesList.sort((a, b) {
          final indexA = orderMap[a.id] ?? (999999 + (a.id ?? 0));
          final indexB = orderMap[b.id] ?? (999999 + (b.id ?? 0));
          return indexA.compareTo(indexB);
        });
      }
      _games = gamesList;
      if (_selectedGameIdx >= _games.length) {
        _selectedGameIdx = _games.isNotEmpty ? _games.length - 1 : 0;
      }
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching games: $e');
    }
  }

  Future<void> reorderGames(int oldIndex, int newIndex) async {
    if (oldIndex < 0 || oldIndex >= _games.length || newIndex < 0 || newIndex >= _games.length) return;

    final game = _games.removeAt(oldIndex);
    _games.insert(newIndex, game);

    // Maintain focus on the moved item
    if (_focusedRowIdx == oldIndex) {
      _focusedRowIdx = newIndex;
    } else if (oldIndex < _focusedRowIdx && newIndex >= _focusedRowIdx) {
      _focusedRowIdx--;
    } else if (oldIndex > _focusedRowIdx && newIndex <= _focusedRowIdx) {
      _focusedRowIdx++;
    }

    notifyListeners();

    final orderStr = _games.map((g) => g.id).whereType<int>().join(',');
    _settings['games_order'] = orderStr;
    await DatabaseHelper.instance.saveSetting('games_order', orderStr);
  }

  Future<void> fetchSettings() async {
    try {
      _settings = await DatabaseHelper.instance.getSettings();
      notifyListeners();
    } catch (e) {
      debugPrint('Error fetching settings: $e');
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
    _playSound('select');
    _runningGameName = game.name;
    _isGameRunning = true;
    notifyListeners();

    // Clear decoded images from memory during gameplay to release all RAM
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();

    try {
      await LauncherService.instance.launchGame(game, _settings);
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
      if (direction == 'down') {
        if (_focusedRowIdx == -1) {
          if (_games.isNotEmpty) {
            _focusedRowIdx = 0;
            navigated = true;
          }
        } else if (_focusedRowIdx + 4 < _games.length) {
          _focusedRowIdx += 4;
          navigated = true;
        } else if (_focusedRowIdx + 4 >= _games.length && _focusedRowIdx < _games.length - 1) {
          _focusedRowIdx = _games.length - 1;
          navigated = true;
        }
      } else if (direction == 'up') {
        if (_focusedRowIdx >= 4) {
          _focusedRowIdx -= 4;
          navigated = true;
        } else if (_focusedRowIdx >= 0) {
          _focusedRowIdx = -1;
          navigated = true;
        }
      } else if (direction == 'left') {
        if (_focusedRowIdx > 0 && _focusedRowIdx % 4 != 0) {
          _focusedRowIdx--;
          navigated = true;
        }
      } else if (direction == 'right') {
        if (_focusedRowIdx != -1 && _focusedRowIdx < _games.length - 1 && _focusedRowIdx % 4 != 3) {
          _focusedRowIdx++;
          navigated = true;
        }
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
      if (!_isAppActive || _isGameRunning) return;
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
    if (name != 'navigate' && name != 'select' && name != 'back') {
      return;
    }

    if (name == 'navigate') {
      final now = DateTime.now();
      if (_lastNavigateTime != null && now.difference(_lastNavigateTime!).inMilliseconds < 110) {
        return;
      }
      _lastNavigateTime = now;
    }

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

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isAppActive = state == AppLifecycleState.resumed;
    debugPrint('[Dart] App lifecycle changed: state = $state, _isAppActive = $_isAppActive');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
