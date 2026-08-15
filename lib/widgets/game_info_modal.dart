// lib/widgets/game_info_modal.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/game.dart';
import '../services/path_resolver.dart';
import '../widgets/nebula_image.dart';

/// Cinematic info pop-up for a game.
///
/// Background image fills the card width at full native resolution (BoxFit.fitWidth).
/// The card height adapts to the image's natural aspect ratio so the whole image
/// is always visible with no horizontal cropping.  A gradient fades the bottom of
/// the image to dark, with the logo and game details floating over it.
/// Dismiss by pressing Escape or tapping the dark backdrop.
class GameInfoModal extends StatefulWidget {
  final Game game;
  final VoidCallback onPlay;
  final VoidCallback onEdit;

  const GameInfoModal({
    super.key,
    required this.game,
    required this.onPlay,
    required this.onEdit,
  });

  @override
  State<GameInfoModal> createState() => _GameInfoModalState();
}

class _GameInfoModalState extends State<GameInfoModal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  DateTime? _resolvedLastPlayed;
  late final FocusNode _focusNode;
  bool _isDismissing = false;
  AppProvider? _appProvider;

  @override
  void initState() {
    super.initState();
    _appProvider = Provider.of<AppProvider>(context, listen: false);
    _focusNode = FocusNode()..requestFocus();
    _resolvedLastPlayed = widget.game.lastPlayed;
    _resolveSteamLastPlayed();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    )..forward();
    _fadeAnim = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );

    // Register back button handler for controller/gamepad
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _appProvider != null) {
        _appProvider!.onInfoModalCloseRequested = () {
          _dismiss();
        };
        _appProvider!.onInfoModalPlayRequested = () {
          _dismiss();
          widget.onPlay();
        };
      }
    });
  }

  Future<void> _resolveSteamLastPlayed() async {
    if (widget.game.launchType == 'steam') {
      final steamLastPlayed = await PathResolver.getSteamLastPlayed(widget.game.executablePath);
      if (steamLastPlayed != null && mounted) {
        setState(() {
          _resolvedLastPlayed = steamLastPlayed;
        });
      }
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    // Unregister callback safely using stored provider reference
    _appProvider?.onInfoModalCloseRequested = null;
    _appProvider?.onInfoModalPlayRequested = null;
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_isDismissing) return;
    _isDismissing = true;
    // Clear callback immediately to unlock main screen inputs
    _appProvider?.onInfoModalCloseRequested = null;
    _appProvider?.onInfoModalPlayRequested = null;
    await _controller.reverse();
    if (mounted) Navigator.of(context).pop();
  }

  String _launchTypeLabel(String type) {
    switch (type) {
      case 'steam':    return 'Steam';
      case 'epic':     return 'Epic Games';
      case 'apk':      return 'Android APK';
      case 'emulator': return 'Retro Emulator';
      default:         return 'PC Executable';
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '—';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;

    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: (event) {
        if (event is! KeyDownEvent) return;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.escape) {
          _dismiss();
        } else if (key == LogicalKeyboardKey.enter) {
          _dismiss();
          widget.onPlay();
        }
      },
      child: FadeTransition(
        opacity: _fadeAnim,
        child: GestureDetector(
          onTap: _dismiss,
          child: Container(
            color: Colors.black.withValues(alpha: 0.88),
            child: Center(
              child: GestureDetector(
                onTap: () {},
                child: ScaleTransition(
                  scale: _scaleAnim,
                  child: Material(
                    color: Colors.transparent,
                    child: _buildCard(context, game),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, Game game) {
    final screenSize = MediaQuery.sizeOf(context);
    final cardWidth = (screenSize.width * 0.90).clamp(640.0, 1440.0);
    // Height is driven by the image's natural aspect ratio via BoxFit.fitWidth.
    // We cap it so very tall images don't overflow the screen.
    final maxCardHeight = screenSize.height * 0.85;

    // Hero priority: background → card → cover
    final heroPath = game.backgroundImage.isNotEmpty
        ? game.backgroundImage
        : game.cardImage.isNotEmpty
            ? game.cardImage
            : game.coverImage;

    final hasLogo = game.logoImage.isNotEmpty;

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: cardWidth,
          maxHeight: maxCardHeight,
        ),
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Stack(
            children: [

              // ── 1. Image — full-width, height follows aspect ratio ────────
              // Explicit width forces Flutter to compute height proportionally
              // so the entire image is visible without any horizontal cropping.
              if (heroPath.isNotEmpty)
                _FullQualityImage(
                  path: heroPath,
                  width: cardWidth,
                  fit: BoxFit.fitWidth,
                )
              else
                SizedBox(
                  width: cardWidth,
                  height: 360,
                  child: Container(color: const Color(0xFF05070C)),
                ),

              // ── 2. Gradient fade: transparent → dark navy at bottom ───────
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.30, 0.60, 0.80, 1.0],
                      colors: [
                        Colors.transparent,
                        Colors.transparent,
                        const Color(0xFF05070C).withValues(alpha: 0.55),
                        const Color(0xFF05070C).withValues(alpha: 0.88),
                        const Color(0xFF05070C),
                      ],
                    ),
                  ),
                ),
              ),

              // ── 3. Subtle left-edge vignette ─────────────────────────────
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [
                        const Color(0xFF05070C).withValues(alpha: 0.45),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.35],
                    ),
                  ),
                ),
              ),

              // ── 4. Content: logo + details float over the gradient bottom ─
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(40, 0, 40, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [

                      // Logo — sits over the gradient, above the text
                      if (hasLogo)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: SizedBox(
                            height: 86,
                            child: NebulaImage(
                              game.logoImage,
                              fit: BoxFit.fitHeight,
                              alignment: Alignment.centerLeft,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            game.name.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.0,
                              shadows: [
                                Shadow(
                                  color: Colors.black87,
                                  blurRadius: 16,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Developer
                      if (game.developer.isNotEmpty) ...[
                        Text(
                          game.developer.toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Description
                      if (game.description.isNotEmpty) ...[
                        Text(
                          game.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 13,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Meta chips
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _MetaChip(
                            icon: Icons.sports_esports_outlined,
                            label: _launchTypeLabel(game.launchType),
                          ),
                          _MetaChip(
                            icon: Icons.play_circle_outline,
                            label: '${game.playCount} plays',
                          ),
                          if (game.createdAt != null)
                            _MetaChip(
                              icon: Icons.calendar_today_outlined,
                              label: 'Added ${_formatDate(game.createdAt)}',
                            ),
                          if (_resolvedLastPlayed != null)
                            _MetaChip(
                              icon: Icons.history_outlined,
                              label: 'Played ${_formatDate(_resolvedLastPlayed)}',
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // PLAY NOW button
                      SizedBox(
                        width: double.infinity,
                        child: _PlayButton(
                          onTap: () {
                            _dismiss();
                            widget.onPlay();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Helper widgets ───────────────────────────────────────────────────────────

class _MetaChip extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MetaChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: const Color(0xFF64748B)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF94A3B8),
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayButton extends StatefulWidget {
  final VoidCallback onTap;
  const _PlayButton({required this.onTap});

  @override
  State<_PlayButton> createState() => _PlayButtonState();
}

class _PlayButtonState extends State<_PlayButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            color: _hovered ? Colors.white : const Color(0xF2FFFFFF),
            borderRadius: BorderRadius.circular(12),
            boxShadow: _hovered
                ? [
                    BoxShadow(
                      color: Colors.white.withValues(alpha: 0.18),
                      blurRadius: 24,
                      spreadRadius: 1,
                    ),
                  ]
                : [],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.play_arrow_rounded, size: 20, color: Colors.black),
              SizedBox(width: 8),
              Text(
                'PLAY NOW',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Full-quality image renderer ─────────────────────────────────────────────

/// Renders an image at its **full native resolution** — no cacheWidth /
/// cacheHeight decode limit — so the art is always pixel-perfect.
///
/// Pass [width] to let Flutter compute height proportionally from the
/// image's natural aspect ratio (used to drive the Stack's own height).
class _FullQualityImage extends StatelessWidget {
  final String path;
  final BoxFit fit;
  final double? width;

  const _FullQualityImage({
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) return const SizedBox.shrink();

    final provider = Provider.of<AppProvider>(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final int? cacheWidthVal = width != null ? (width! * dpr).round() : null;

    Widget imageWidget;
    if (path.startsWith('assets/')) {
      imageWidget = Image.asset(
        path,
        fit: fit,
        width: width,
        cacheWidth: cacheWidthVal,
        gaplessPlayback: true,
      );
    } else {
      final file = PathResolver.resolve(path);
      if (file.existsSync()) {
        imageWidget = Image.file(
          file,
          fit: fit,
          width: width,
          cacheWidth: cacheWidthVal,
          gaplessPlayback: true,
        );
      } else {
        imageWidget = Container(color: const Color(0xFF05070C));
      }
    }

    return TickerMode(
      enabled: provider.isAppActive,
      child: imageWidget,
    );
  }
}
