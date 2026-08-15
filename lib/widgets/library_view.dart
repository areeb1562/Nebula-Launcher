import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/game.dart';
import '../widgets/nebula_image.dart';

class LibraryView extends StatelessWidget {
  const LibraryView({super.key});

  String _formatDate(DateTime? date) {
    if (date == null) return 'May 21, 2026';
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    final games = provider.games;
    final focusedIdx = provider.focusedRowIdx;

    return GestureDetector(
      onTap: () {
        if (provider.activeDropdownIdx != -1) {
          provider.setActiveDropdownIdx(-1);
          provider.playSound('back');
        }
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        color: const Color(0xFF05070C),
        padding: const EdgeInsets.only(left: 100, right: 100, top: 96, bottom: 24),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Bar
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LIBRARY',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Manage and organize your game collection.',
                    style: TextStyle(fontSize: 12, color: const Color(0xFF64748B)),
                  ),
                ],
              ),
              // Add Game Button
              MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: () => provider.setAddModalOpen(true),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: focusedIdx == -1 ? Colors.white : Colors.white.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: focusedIdx == -1 ? Colors.white : Colors.transparent,
                        width: 2,
                      ),
                      boxShadow: focusedIdx == -1
                          ? [
                              BoxShadow(
                                color: Colors.white.withOpacity(0.3),
                                blurRadius: 15,
                                spreadRadius: 1,
                              )
                            ]
                          : [],
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.add,
                          size: 16,
                          color: focusedIdx == -1 ? Colors.black : Colors.white,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'ADD GAME',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: focusedIdx == -1 ? Colors.black : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // List Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Colors.white10),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'ALL GAMES (${games.length})',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF64748B),
                    letterSpacing: 1.0,
                  ),
                ),
                Text(
                  'DATE ADDED',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF64748B),
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Scrollable Game Grid (4 columns, smaller covers)
          Expanded(
            child: games.isEmpty
                ? const Center(
                    child: Text(
                      'No games in library.',
                      style: TextStyle(color: Color(0xFF64748B)),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final gridWidth = constraints.maxWidth;
                      final cellWidth = (gridWidth - (24 * 3)) / 4;
                      final cellHeight = cellWidth * (430 / 920) + 72;
                      final childAspectRatio = cellWidth / cellHeight;

                      return GridView.builder(
                        padding: const EdgeInsets.only(bottom: 24),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          crossAxisSpacing: 24,
                          mainAxisSpacing: 24,
                          childAspectRatio: childAspectRatio,
                        ),
                        itemCount: games.length,
                        itemBuilder: (context, i) {
                          final game = games[i];
                          final isRowFocused = focusedIdx == i;

                          return DragTarget<int>(
                            onWillAcceptWithDetails: (details) => details.data != i,
                            onAcceptWithDetails: (details) {
                              provider.reorderGames(details.data, i);
                            },
                            builder: (context, candidateData, rejectedData) {
                              final isHovered = candidateData.isNotEmpty;
                              final isAnyDropdownOpen = provider.activeDropdownIdx != -1;
                              return Draggable<int>(
                                data: i,
                                maxSimultaneousDrags: isAnyDropdownOpen ? 0 : 1,
                                feedback: Opacity(
                                  opacity: 0.7,
                                  child: Material(
                                    color: Colors.transparent,
                                    child: SizedBox(
                                      width: cellWidth,
                                      child: _buildCardItem(
                                        context,
                                        provider,
                                        game,
                                        i,
                                        isFocused: false,
                                        isDraggingHover: false,
                                      ),
                                    ),
                                  ),
                                ),
                                childWhenDragging: Opacity(
                                  opacity: 0.3,
                                  child: _buildCardItem(
                                    context,
                                    provider,
                                    game,
                                    i,
                                    isFocused: false,
                                    isDraggingHover: false,
                                  ),
                                ),
                                child: _buildCardItem(
                                  context,
                                  provider,
                                  game,
                                  i,
                                  isFocused: isRowFocused,
                                  isDraggingHover: isHovered,
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}

  Widget _buildCardItem(
    BuildContext context,
    AppProvider provider,
    Game game,
    int index, {
    required bool isFocused,
    required bool isDraggingHover,
  }) {
    final isDropdownOpen = provider.activeDropdownIdx == index;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: isFocused
                ? const Color(0x661E293B)
                : isDraggingHover
                    ? Colors.blue.withOpacity(0.1)
                    : const Color(0x191E293B),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isFocused
                  ? const Color(0xFF3B82F6)
                  : isDraggingHover
                      ? Colors.blue
                      : Colors.white.withOpacity(0.05),
              width: 2.0,
            ),
            boxShadow: [
              BoxShadow(
                color: isFocused
                    ? const Color(0xFF3B82F6).withOpacity(0.3)
                    : Colors.transparent,
                blurRadius: 15,
                spreadRadius: 1,
              )
            ],
          ),
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: 1.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Cover artwork (wide banner) with aspect ratio 920:430
                AspectRatio(
                  aspectRatio: 920 / 430,
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withOpacity(0.05)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: MouseRegion(
                              cursor: SystemMouseCursors.click,
                              child: GestureDetector(
                                onTap: () {
                                  provider.setFocusedRowIdx(index);
                                  provider.setSelectedGameForEdit(game);
                                },
                                child: _buildCoverContent(game, provider),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Details row under the image (exactly matching screenshot layout)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Left side: Name & Developer
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            game.name.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            game.developer.isNotEmpty ? game.developer.toUpperCase() : 'UNKNOWN DEVELOPER',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.4),
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Right side: Date Added & Icons (Platform + Popup Menu)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _formatDate(game.createdAt).toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF64748B),
                            fontSize: 8,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _platformIcon(game),
                            const SizedBox(width: 6),
                            _buildPopupMenuButton(context, provider, game, index),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (isDropdownOpen)
          Positioned(
            right: 8,
            bottom: 36,
            child: _buildCustomDropdown(context, provider, game, index),
          ),
      ],
    );
  }

  Widget _buildPopupMenuButton(BuildContext context, AppProvider provider, Game game, int index) {
    final isDropdownOpen = provider.activeDropdownIdx == index;
    return GestureDetector(
      onTap: () {
        provider.playSound('select');
        if (isDropdownOpen) {
          provider.setActiveDropdownIdx(-1);
        } else {
          provider.setActiveDropdownIdx(index);
          provider.setFocusedDropdownItemIdx(0);
        }
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Icon(
          Icons.more_vert,
          color: isDropdownOpen ? Colors.white : const Color(0xFF64748B),
          size: 14,
        ),
      ),
    );
  }

  Widget _buildCustomDropdown(BuildContext context, AppProvider provider, Game game, int index) {
    final idx = provider.games.indexOf(game);
    final options = [
      {'label': 'PLAY', 'icon': Icons.play_arrow_rounded},
      {'label': 'EDIT DETAILS', 'icon': Icons.edit_rounded},
      if (idx > 0) {'label': 'MOVE BACKWARD', 'icon': Icons.arrow_back_rounded},
      if (idx < provider.games.length - 1) {'label': 'MOVE FORWARD', 'icon': Icons.arrow_forward_rounded},
      {'label': 'DELETE', 'icon': Icons.delete_forever_rounded},
    ];

    return Container(
      width: 160,
      decoration: BoxDecoration(
        color: const Color(0xFA0F172A),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF3B82F6).withOpacity(0.4), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.6),
            blurRadius: 20,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: const Color(0xFF3B82F6).withOpacity(0.08),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(options.length, (optIdx) {
          final opt = options[optIdx];
          final isOptFocused = provider.focusedDropdownItemIdx == optIdx;
          final isDelete = opt['label'] == 'DELETE';

          return GestureDetector(
            onTap: () {
              provider.triggerDropdownAction(context, forceActionIdx: optIdx);
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isOptFocused ? const Color(0xFF1E293B) : Colors.transparent,
                ),
                child: Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 3,
                      height: 14,
                      decoration: BoxDecoration(
                        color: isOptFocused 
                            ? (isDelete ? Colors.redAccent : const Color(0xFF3B82F6))
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(1.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      opt['icon'] as IconData,
                      size: 15,
                      color: isDelete 
                          ? Colors.redAccent 
                          : (isOptFocused ? const Color(0xFF3B82F6) : const Color(0xFF64748B)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        opt['label'] as String,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isDelete 
                              ? Colors.redAccent 
                              : (isOptFocused ? Colors.white : const Color(0xFF94A3B8)),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildCoverContent(Game game, AppProvider provider) {
    final path = game.coverImage;
    if (path.isNotEmpty && !path.endsWith('.svg')) {
      return NebulaImage(
        path,
        fit: BoxFit.cover,
      );
    }
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1F2937),
            Color(0xFF111827),
          ],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            game.name.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  Widget _platformIcon(Game game) {
    switch (game.launchType) {
      case 'pc':
        return const Icon(Icons.computer, size: 14, color: Colors.white70);
      case 'steam':
        return const Icon(Icons.videogame_asset, size: 14, color: Colors.white70);
      case 'epic':
        return const Icon(Icons.bolt, size: 14, color: Colors.white70);
      case 'apk':
        return const Icon(Icons.android, size: 14, color: Colors.white70);
      case 'emulator':
        return const Icon(Icons.gamepad, size: 14, color: Colors.white70);
      default:
        return const SizedBox.shrink();
    }
  }
}
