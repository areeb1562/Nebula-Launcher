import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../widgets/header.dart';
import '../widgets/dashboard_view.dart';
import '../widgets/library_view.dart';
import '../widgets/game_drawer.dart';
import '../widgets/add_game_modal.dart';
import '../widgets/profile_drawer.dart';
import '../widgets/boot_splash_screen.dart';
import '../widgets/game_info_modal.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  bool _showBootSplash = true;
  bool _profileDrawerHasOpened = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  /// Shows the [GameInfoModal] for [game] using a transparent dialog overlay.
  void _showInfoModal(AppProvider provider, game) {
    provider.playSound('select');
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      barrierDismissible: true,
      builder: (_) => GameInfoModal(
        game: game,
        onPlay: () => provider.playGame(game),
        onEdit: () => provider.setSelectedGameForEdit(game),
      ),
    );
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return false;

    final provider = Provider.of<AppProvider>(context, listen: false);

    // Always intercept Escape to go back / close sidebar/modal
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (!provider.isGameRunning && !_showBootSplash) {
        provider.handleBack();
        return true;
      }
    }

    final isSidebarOpen = provider.isProfileDrawerOpen ||
                          provider.selectedGameForEdit != null ||
                          provider.isAddModalOpen ||
                          provider.isInfoModalOpen;

    if (key == LogicalKeyboardKey.keyP && !isSidebarOpen && !provider.isGameRunning && !_showBootSplash) {
      provider.setProfileDrawerOpen(true);
      return true;
    }

    if (isSidebarOpen || provider.isGameRunning || _showBootSplash) {
      return false; // Let the event propagate to TextFields and buttons
    }

    provider.setActiveInput('keyboard');
    if (key == LogicalKeyboardKey.f11) {
      final isFullscreen = provider.settings['fullscreen_mode'] == 'true';
      final newFullscreen = !isFullscreen;
      provider.updateSetting('fullscreen_mode', newFullscreen ? 'true' : 'false');
      try {
        const platform = MethodChannel('com.nebula.launcher/window');
        platform.invokeMethod('setFullscreen', newFullscreen);
      } catch (e) {
        debugPrint('Failed to toggle fullscreen: $e');
      }
      return true;
    } else if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      provider.handleNavigate('up');
      return true;
    } else if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      provider.handleNavigate('down');
      return true;
    } else if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      provider.handleNavigate('left');
      return true;
    } else if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      provider.handleNavigate('right');
      return true;
    } else if (key == LogicalKeyboardKey.enter) {
      // When the info button is focused on the dashboard, show the info modal
      // instead of the edit drawer.
      if (provider.currentView == 'dashboard' &&
          provider.focusedElement == 'info-btn' &&
          provider.games.isNotEmpty) {
        _showInfoModal(provider, provider.games[provider.selectedGameIdx]);
      } else if (provider.currentView == 'library' && provider.activeDropdownIdx != -1) {
        provider.triggerDropdownAction(context);
      } else {
        provider.handleSelect();
      }
      return true;
    } else if (key == LogicalKeyboardKey.escape) {
      provider.handleBack();
      return true;
    } else if (key == LogicalKeyboardKey.tab) {
      provider.handleMenu();
      return true;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    final isEditDrawerOpen = provider.selectedGameForEdit != null;

    if (provider.isProfileDrawerOpen && !_profileDrawerHasOpened) {
      _profileDrawerHasOpened = true;
    }

    // Register the info modal callback so gamepad/keyboard can also trigger it.
    provider.onInfoRequested = () {
      if (provider.games.isNotEmpty) {
        _showInfoModal(provider, provider.games[provider.selectedGameIdx]);
      }
    };

    // Register custom dropdown callback
    provider.onDropdownActionRequested = () {
      provider.triggerDropdownAction(context);
    };

    final cursor = (provider.activeInput == 'xbox' || provider.activeInput == 'playstation')
        ? SystemMouseCursors.none
        : MouseCursor.defer;

    return MouseRegion(
      cursor: cursor,
      onHover: (_) {
        if (provider.activeInput == 'xbox' || provider.activeInput == 'playstation') {
          provider.setActiveInput('keyboard');
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            // Main views row
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Inner view container (shrinks when drawer opens)
                Expanded(
                  child: Stack(
                    children: [
                      // Active view (Dashboard / Library) with cross-fade transition
                      Positioned.fill(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 150),
                          switchInCurve: Curves.easeIn,
                          switchOutCurve: Curves.easeOut,
                          child: provider.currentView == 'dashboard'
                              ? const DashboardView(key: ValueKey('dashboard'))
                              : const LibraryView(key: ValueKey('library')),
                        ),
                      ),
  
                      // Absolute Header overlaid on top
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Header(),
                      ),
  
                      // Footer console prompts
                      if (Platform.isWindows || Platform.isLinux || Platform.isMacOS)
                        Positioned(
                          bottom: 24,
                          right: 56,
                          child: _buildFooterPrompts(provider),
                        ),
                    ],
                  ),
                ),
                // Edit Game Drawer (slides in on the right, shrinking layout width)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  width: isEditDrawerOpen ? 420 : 0,
                  child: ClipRect(
                    child: OverflowBox(
                      minWidth: 420,
                      maxWidth: 420,
                      alignment: Alignment.topRight,
                      child: isEditDrawerOpen
                          ? Semantics(excludeSemantics: true, child: const RepaintBoundary(child: GameDrawer()))
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
  
              ],
            ),
  
            // Profile Drawer (slides in on the right as an overlay)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              top: 0,
              bottom: 0,
              right: provider.isProfileDrawerOpen ? 0 : -320,
              width: 320,
              child: _profileDrawerHasOpened
                  ? Semantics(
                      excludeSemantics: !provider.isProfileDrawerOpen,
                      child: const RepaintBoundary(
                        child: ProfileDrawer(),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
  
            // Add Game slide-over overlay (slides in on the right with dark blur backdrop)
            if (provider.isAddModalOpen)
              Positioned.fill(
                child: Semantics(
                  excludeSemantics: true,
                  child: const RepaintBoundary(
                    child: AddGameModal(),
                  ),
                ),
              ),
  
            // Boot Splash Screen overlay
            if (_showBootSplash)
              Positioned.fill(
                child: BootSplashScreen(
                  onFinished: () {
                    setState(() {
                      _showBootSplash = false;
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooterPrompts(AppProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.03)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDynamicPrompt(provider, 'Enter', 'A', 'SELECT'),
          const SizedBox(width: 16),
          _buildDynamicPrompt(provider, 'Esc', 'B', 'BACK'),
          const SizedBox(width: 16),
          _buildDynamicPrompt(provider, 'Tab', 'START', 'MENU'),
        ],
      ),
    );
  }

  Widget _buildDynamicPrompt(AppProvider provider, String keyName, String buttonName, String action) {
    final activeInput = provider.activeInput;
    final controllerStyle = provider.controllerStyle;
    final isController = activeInput == 'xbox' || activeInput == 'playstation';

    Widget buttonWidget;
    if (isController) {
      Color bg = const Color(0xFF1E293B);
      Color shadowColor = Colors.transparent;
      String label = buttonName;

      // Handle controller styles (Xbox vs PlayStation)
      if (controllerStyle == 'playstation') {
        if (buttonName == 'A') {
          label = '✕';
          bg = const Color(0xFF2563EB); // PlayStation Blue (blue-600)
          shadowColor = const Color(0xFF3B82F6).withOpacity(0.2); // blue-500/20
        } else if (buttonName == 'B') {
          label = '◯';
          bg = const Color(0xFFDC2626); // PlayStation Red (red-600)
          shadowColor = const Color(0xFFEF4444).withOpacity(0.2); // red-500/20
        }
      } else {
        // Xbox style
        if (buttonName == 'A') {
          label = 'A';
          bg = const Color(0xFF16A34A); // Xbox Green (green-600)
          shadowColor = const Color(0xFF22C55E).withOpacity(0.2); // green-500/20
        } else if (buttonName == 'B') {
          label = 'B';
          bg = const Color(0xFFDC2626); // Xbox Red (red-600)
          shadowColor = const Color(0xFFEF4444).withOpacity(0.2); // red-500/20
        }
      }

      if (buttonName == 'START') {
        buttonWidget = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B), // slate-800
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white.withOpacity(0.15)),
          ),
          alignment: Alignment.center,
          child: const Text(
            '☰',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              height: 1.0,
            ),
          ),
        );
      } else {
        double fontSize = 11.0;
        if (label == '✕' || label == '◯') {
          fontSize = 12.0;
        }

        buttonWidget = Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: bg,
            shape: BoxShape.circle,
            boxShadow: shadowColor != Colors.transparent
                ? [
                    BoxShadow(
                      color: shadowColor,
                      blurRadius: 4,
                      spreadRadius: 1,
                    )
                  ]
                : [],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.bold,
              color: Colors.white,
              height: 1.0,
            ),
          ),
        );
      }
    } else {
      buttonWidget = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Text(
          keyName,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.white,
            fontFamily: 'monospace',
            height: 1.0,
          ),
        ),
      );
    }

    final badgeKey = '${activeInput}_${keyName}_${buttonName}_${controllerStyle}';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          transitionBuilder: (child, animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: SizedBox(
            key: ValueKey<String>(badgeKey),
            child: buttonWidget,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          action,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: Color(0xFF94A3B8), // slate-400
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
}
