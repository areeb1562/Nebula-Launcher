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

    return Container(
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
                : GridView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      crossAxisSpacing: 24,
                      mainAxisSpacing: 24,
                      childAspectRatio: 1.48, // Taller cells to support 920:340 cover and detailed card text below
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
                          return Draggable<int>(
                            data: i,
                            feedback: Opacity(
                              opacity: 0.7,
                              child: Material(
                                color: Colors.transparent,
                                child: SizedBox(
                                  width: (MediaQuery.of(context).size.width - 200 - 72) / 4,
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
                  ),
          ),
        ],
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
    return AnimatedContainer(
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
          width: isFocused || isDraggingHover ? 2.0 : 1.5,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: const Color(0xFF3B82F6).withOpacity(0.4),
                  blurRadius: 15,
                  spreadRadius: 1,
                )
              ]
            : [],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cover artwork (wide banner) with aspect ratio 920:340
          Expanded(
            child: AspectRatio(
              aspectRatio: 920 / 340,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withOpacity(0.05)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    // Gesture Detector ONLY around the cover image artwork with rounded corners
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
          ),
          const SizedBox(height: 10),
          // Details row under the image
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
                      _buildPopupMenuButton(context, provider, game),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPopupMenuButton(BuildContext context, AppProvider provider, Game game) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, color: Color(0xFF64748B), size: 14),
      padding: EdgeInsets.zero,
      color: const Color(0xFF0F172A),
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: Colors.white10),
      ),
      onSelected: (val) async {
        if (val == 'play') {
          provider.playGame(game);
        } else if (val == 'edit') {
          provider.setSelectedGameForEdit(game);
        } else if (val == 'move_backward') {
          final idx = provider.games.indexOf(game);
          if (idx > 0) {
            await provider.reorderGames(idx, idx - 1);
          }
        } else if (val == 'move_forward') {
          final idx = provider.games.indexOf(game);
          if (idx < provider.games.length - 1) {
            await provider.reorderGames(idx, idx + 1);
          }
        } else if (val == 'delete') {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF0F172A),
              title: const Text('DELETE GAME', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              content: Text('Are you sure you want to delete ${game.name}?', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('CANCEL', style: TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('DELETE', style: TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          );
          if (confirm == true && game.id != null) {
            await provider.deleteGame(game.id!);
          }
        }
      },
      itemBuilder: (context) {
        final idx = provider.games.indexOf(game);
        return [
          const PopupMenuItem(
            value: 'play',
            child: Row(
              children: [
                Icon(Icons.play_arrow, color: Colors.green, size: 16),
                SizedBox(width: 8),
                Text('Play Game', style: TextStyle(fontSize: 11, color: Colors.white)),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'edit',
            child: Row(
              children: [
                Icon(Icons.edit, color: Colors.blue, size: 16),
                SizedBox(width: 8),
                Text('Edit Details', style: TextStyle(fontSize: 11, color: Colors.white)),
              ],
            ),
          ),
          if (idx > 0)
            const PopupMenuItem(
              value: 'move_backward',
              child: Row(
                children: [
                  Icon(Icons.arrow_back, color: Colors.orange, size: 16),
                  SizedBox(width: 8),
                  Text('Move Backward', style: TextStyle(fontSize: 11, color: Colors.white)),
                ],
              ),
            ),
          if (idx < provider.games.length - 1)
            const PopupMenuItem(
              value: 'move_forward',
              child: Row(
                children: [
                  Icon(Icons.arrow_forward, color: Colors.orange, size: 16),
                  SizedBox(width: 8),
                  Text('Move Forward', style: TextStyle(fontSize: 11, color: Colors.white)),
                ],
              ),
            ),
          const PopupMenuDivider(height: 1),
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete, color: Colors.red, size: 16),
                SizedBox(width: 8),
                Text('Delete', style: TextStyle(fontSize: 11, color: Colors.red)),
              ],
            ),
          ),
        ];
      },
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
