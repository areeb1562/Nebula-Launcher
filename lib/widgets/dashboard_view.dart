import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/game.dart';
import '../widgets/nebula_image.dart';
import '../widgets/game_info_modal.dart';

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  late final ScrollController _scrollController;
  bool _isUserScrolling = false;

  void _showInfoModal(BuildContext context, AppProvider provider, Game game) {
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

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToIndex(int index, int totalGames, double cardWidth, double cardSpacing, double sidePadding) {
    if (!_scrollController.hasClients) return;
    if (_isUserScrolling) return;
    
    final viewportWidth = _scrollController.position.viewportDimension;
    final cardOffset = index * (cardWidth + cardSpacing) + sidePadding; 
    final scrollTo = cardOffset - (viewportWidth / 2) + (cardWidth / 2);
    
    _scrollController.animateTo(
      scrollTo.clamp(0.0, _scrollController.position.maxScrollExtent),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    final games = provider.games;
    final selectedIdx = provider.selectedGameIdx;
    final isCarouselFocused = provider.focusedElement == 'carousel';

    final screenHeight = MediaQuery.of(context).size.height;
    final availableHeight = (screenHeight * 0.45) - 58.0;

    // We want the card to fit nicely within availableHeight, leaving room for focus scaling (1.08x)
    double cardHeight = (availableHeight - 20.0) / 1.08;
    // Clamp the card height between a reasonable minimum and the original maximum 2xl height (390.0)
    if (cardHeight < 120.0) cardHeight = 120.0;
    if (cardHeight > 390.0) cardHeight = 390.0;

    // Maintain a perfect 2:3 card aspect ratio
    final cardWidth = cardHeight * 2 / 3;
    const double cardSpacing = 20.0;
    const double sidePadding = 100.0;

    if (games.isEmpty) {
      return Container(
        color: const Color(0xFF05070C),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Text(
                'No games added yet.',
                style: TextStyle(fontSize: 18, color: Color(0xFF64748B)),
              ),
              SizedBox(height: 8),
              Text(
                'Open the Library (Tab) and press "Add Game".',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      );
    }

    final selectedGame = games[selectedIdx];

    // Trigger centering animation when selected index changes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToIndex(selectedIdx, games.length, cardWidth, cardSpacing, sidePadding);
    });

    return Container(
      color: Colors.black,
      child: Column(
        children: [
          // 1. HERO SECTION (Aspect ratio 3840/1240 matches background image)
          Expanded(
            flex: 11,
            child: ClipRect(
              child: Stack(
                children: [
                  // Ambient Glow & Crisp Wallpaper Background (Cross-fade & Scale-down Zoom)
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: Transform.scale(
                        scale: 1.0,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 500),
                          switchInCurve: Curves.easeInOut,
                          switchOutCurve: Curves.easeInOut,
                          transitionBuilder: (Widget child, Animation<double> animation) {
                            final scaleAnimation = Tween<double>(begin: 1.05, end: 1.0).animate(
                              CurvedAnimation(parent: animation, curve: Curves.easeInOut),
                            );
                            return FadeTransition(
                              opacity: animation,
                              child: ScaleTransition(
                                scale: scaleAnimation,
                                child: child,
                              ),
                            );
                          },
                          child: Stack(
                            key: ValueKey<int>(selectedGame.id ?? -1),
                            children: [
                              // Blurred backdrop glow — isolated in a RepaintBoundary so it only
                              // re-rasterises when the selected game changes, not on every input event.
                              // (Skipped entirely in low-performance mode to save GPU.)
                              if (provider.settings['low_performance_mode'] != 'true')
                                Positioned.fill(
                                  child: RepaintBoundary(
                                    child: ImageFiltered(
                                      imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                                      child: AnimatedOpacity(
                                        duration: const Duration(milliseconds: 250),
                                        opacity: isCarouselFocused ? 0.35 : 0.45,
                                        child: _buildImage(selectedGame.backgroundImage, fit: BoxFit.cover, isWallpaper: true),
                                      ),
                                    ),
                                  ),
                                ),
                              // Sharp front-facing hero image
                              Positioned.fill(
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 250),
                                  opacity: isCarouselFocused ? 0.75 : 0.95,
                                  child: _buildImage(selectedGame.backgroundImage, fit: BoxFit.cover, alignment: Alignment.topCenter, isWallpaper: true),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Cinematic Gradients Overlay (Top, Left, Bottom)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            const Color(0xFF05070C),
                            const Color(0xFF05070C).withOpacity(0.7),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.15, 1.0],
                        ),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            const Color(0xFF05070C).withOpacity(0.9),
                            const Color(0xFF05070C).withOpacity(0.6),
                            const Color(0xFF05070C).withOpacity(0.1),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.2, 0.5, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // Hero Details & Controls (Placing absolute left)
                  Positioned(
                    top: 96,
                    bottom: 48,
                    left: 56,
                    right: 56,
                    child: RepaintBoundary(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          // Game Logo or Text Header (Fade & Slide-up Reveal)
                          SizedBox(
                            height: 96,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
                                return Stack(
                                  alignment: Alignment.centerLeft,
                                  children: <Widget>[
                                    ...previousChildren,
                                    if (currentChild != null) currentChild,
                                  ],
                                );
                              },
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, animation) {
                                final offsetAnimation = Tween<Offset>(
                                  begin: const Offset(0.0, 0.2),
                                  end: Offset.zero,
                                ).animate(animation);

                                return FadeTransition(
                                  opacity: animation,
                                  child: SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  ),
                                );
                              },
                              child: Align(
                                key: ValueKey<String>('logo-${selectedGame.id}'),
                                alignment: Alignment.centerLeft,
                                child: SizedBox(
                                  height: 96,
                                  child: selectedGame.logoImage.isNotEmpty
                                      ? _buildImage(
                                          selectedGame.logoImage,
                                          fit: BoxFit.contain,
                                          alignment: Alignment.centerLeft,
                                        )
                                      : Text(
                                          selectedGame.name.toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 36,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 2.0,
                                          ),
                                        ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Description (Fade & Reveal)
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 400),
                            child: Container(
                              key: ValueKey<String>('desc-${selectedGame.id}'),
                              height: 40,
                              width: MediaQuery.of(context).size.width * 0.4,
                              alignment: Alignment.topLeft,
                              child: Text(
                                selectedGame.description.isNotEmpty
                                    ? selectedGame.description
                                    : 'No description provided.',
                                maxLines: 2,
                                textAlign: TextAlign.start,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFFB4C6EF),
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Hero Buttons
                          Row(
                            mainAxisAlignment: MainAxisAlignment.start,
                            children: [
                              // Play Button
                              _buildButton(
                                label: 'PLAY',
                                icon: Icons.play_arrow,
                                isFocused: provider.focusedElement == 'play-btn',
                                onTap: () => provider.playGame(selectedGame),
                              ),
                              const SizedBox(width: 16),
                              // More Info Button
                              _buildButton(
                                label: 'MORE INFO',
                                icon: Icons.info_outline,
                                isFocused: provider.focusedElement == 'info-btn',
                                backgroundColor: const Color(0xCC181D26),
                                onTap: () => _showInfoModal(context, provider, selectedGame),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. GAME CAROUSEL SECTION
          Expanded(
            flex: 9,
            child: Container(
              color: const Color(0xFF05070C),
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 56),
                    child: Text(
                      'YOUR GAMES',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF64748B),
                        letterSpacing: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Horizontal Cards Slider
                  Expanded(
                    child: Stack(
                      children: [
                        // The scrolling cards list
                        Positioned.fill(
                          child: NotificationListener<ScrollNotification>(
                            onNotification: (notification) {
                              if (notification is ScrollStartNotification) {
                                if (notification.dragDetails != null) {
                                  setState(() {
                                    _isUserScrolling = true;
                                  });
                                }
                              } else if (notification is ScrollEndNotification) {
                                setState(() {
                                    _isUserScrolling = false;
                                });
                              }
                              return false;
                            },
                            child: RepaintBoundary(
                              child: ListView.builder(
                                controller: _scrollController,
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: sidePadding),
                                itemCount: games.length,
                                itemBuilder: (context, i) {
                                  final game = games[i];
                                  final isSelected = selectedIdx == i;
                                  final isCarouselFocused = provider.focusedElement == 'carousel';
                                  final isLowPerf = provider.settings['low_performance_mode'] == 'true';

                                  return Center(
                                    child: MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: GestureDetector(
                                        onTap: () {
                                          provider.setSelectedGameIdx(i);
                                          provider.setFocusedElement('carousel');
                                        },
                                        child: AnimatedScale(
                                          scale: isSelected
                                              ? (isCarouselFocused ? 1.08 : 1.05)
                                              : 0.95,
                                          duration: const Duration(milliseconds: 200),
                                          curve: Curves.easeOut,
                                          child: Container(
                                            margin: const EdgeInsets.only(right: cardSpacing),
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(10),
                                              boxShadow: isSelected
                                                  ? [
                                                      BoxShadow(
                                                        color: isCarouselFocused
                                                            ? const Color(0xFF3B82F6).withOpacity(0.6)
                                                            : Colors.white.withOpacity(0.2),
                                                        blurRadius: isCarouselFocused ? 25 : 15,
                                                        spreadRadius: isCarouselFocused ? 2 : 1,
                                                      )
                                                    ]
                                                  : [],
                                            ),
                                            child: AnimatedContainer(
                                              duration: const Duration(milliseconds: 200),
                                              width: cardWidth,
                                              height: cardHeight,
                                              decoration: BoxDecoration(
                                                borderRadius: BorderRadius.circular(10),
                                              ),
                                              clipBehavior: Clip.antiAlias,
                                              child: AnimatedOpacity(
                                                opacity: isSelected ? 1.0 : 0.6,
                                                duration: const Duration(milliseconds: 200),
                                                child: _buildCardContent(game, isLowPerf),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),

                        // Left Cinematic Edge Fade
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: 100,
                          child: IgnorePointer(
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                  colors: [
                                    Color(0xFF05070C),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.only(left: 16),
                              child: selectedIdx > 0
                                  ? const _PulseScrollIndicator(text: '<')
                                  : null,
                            ),
                          ),
                        ),

                        // Right Cinematic Edge Fade
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          width: 100,
                          child: IgnorePointer(
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.centerRight,
                                  end: Alignment.centerLeft,
                                  colors: [
                                    Color(0xFF05070C),
                                    Colors.transparent,
                                  ],
                                ),
                              ),
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 16),
                              child: selectedIdx < games.length - 1
                                  ? const _PulseScrollIndicator(text: '>')
                                  : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildButton({
    required String label,
    required IconData icon,
    required bool isFocused,
    required VoidCallback onTap,
    Color? backgroundColor,
  }) {
    final bg = isFocused ? Colors.white : (backgroundColor ?? Colors.white.withOpacity(0.1));
    final fg = isFocused ? Colors.black : Colors.white;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: isFocused ? Colors.white : Colors.transparent,
              width: 2,
            ),
            boxShadow: isFocused
                ? [
                    BoxShadow(
                      color: Colors.white.withOpacity(0.2),
                      blurRadius: 10,
                      spreadRadius: 1,
                    )
                  ]
                : [],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardContent(Game game, bool isLowPerf) {
    final path = game.cardImage;
    if (path.isNotEmpty && !path.endsWith('.svg')) {
      return NebulaImage(
        path,
        fit: BoxFit.cover,
      );
    }

    // Gorgeous dark gradient placeholder card with text in the middle
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF1F2937),
            Color(0xFF111827),
          ],
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: Center(
        child: Text(
          game.name.toUpperCase(),
          textAlign: TextAlign.center,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.0,
            shadows: [
              Shadow(
                color: Colors.black87,
                offset: Offset(0, 1.5),
                blurRadius: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImage(String path, {required BoxFit fit, Alignment alignment = Alignment.center, bool isWallpaper = false}) {
    return NebulaImage(
      path,
      fit: fit,
      alignment: alignment,
    );
  }
}

class _PulseScrollIndicator extends StatefulWidget {
  final String text;
  const _PulseScrollIndicator({required this.text});

  @override
  State<_PulseScrollIndicator> createState() => _PulseScrollIndicatorState();
}

class _PulseScrollIndicatorState extends State<_PulseScrollIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: 0.2 + (_controller.value * 0.4),
          child: Text(
            widget.text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        );
      },
    );
  }
}
