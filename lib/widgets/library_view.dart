import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/game.dart';
import '../services/path_resolver.dart';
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
      padding: const EdgeInsets.only(left: 56, right: 56, top: 96, bottom: 24),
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
                    color: const Color(0xFF64748B),
                    letterSpacing: 1.0,
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(right: 96),
                  child: Text(
                    'DATE ADDED',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF64748B),
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Scrollable Game Rows
          Expanded(
            child: games.isEmpty
                ? const Center(
                    child: Text(
                      'No games in library.',
                      style: TextStyle(color: const Color(0xFF64748B)),
                    ),
                  )
                : ListView.builder(
                    itemCount: games.length,
                    itemBuilder: (context, i) {
                      final game = games[i];
                      final isRowFocused = focusedIdx == i;

                      return MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: () {
                            provider.setFocusedRowIdx(i);
                            provider.setSelectedGameForEdit(game);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: isRowFocused
                                  ? const Color(0x661E293B)
                                  : const Color(0x191E293B),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isRowFocused ? Colors.white : Colors.white.withOpacity(0.05),
                                width: 1.5,
                              ),
                              boxShadow: isRowFocused
                                  ? [
                                      BoxShadow(
                                        color: Colors.blue.withOpacity(0.2),
                                        blurRadius: 10,
                                        spreadRadius: 1,
                                      )
                                    ]
                                  : [],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Left Side: Grip + Cover + Title Info
                                Expanded(
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.drag_indicator,
                                        size: 16,
                                        color: const Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 12),
                                      // Cover Thumbnail
                                      Container(
                                        width: 80,
                                        height: 40,
                                        decoration: BoxDecoration(
                                          color: Colors.black,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: Colors.white10),
                                        ),
                                        clipBehavior: Clip.antiAlias,
                                        child: _buildCoverContent(game, provider),
                                      ),
                                      const SizedBox(width: 16),
                                      // Name & Developer
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              game.name.toUpperCase(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              game.developer.isNotEmpty
                                                  ? game.developer
                                                  : 'Unknown Developer',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: const Color(0xFF64748B),
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                // Right Side: Date Added + Options
                                Row(
                                  children: [
                                    Text(
                                      _formatDate(game.createdAt),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: const Color(0xFF64748B),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 32),
                                    // Pop-up menu button
                                    _buildPopupMenuButton(context, provider, game),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildPopupMenuButton(BuildContext context, AppProvider provider, Game game) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_horiz, color: const Color(0xFF64748B)),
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
        } else if (val == 'delete') {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: const Color(0xFF0F172A),
              title: const Text('DELETE GAME', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white)),
              content: Text('Are you sure you want to delete ${game.name}?', style: const TextStyle(fontSize: 12, color: const Color(0xFF64748B))),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('CANCEL', style: TextStyle(color: const Color(0xFF64748B), fontSize: 11)),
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
      itemBuilder: (context) => [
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
              Text('Edit Game', style: TextStyle(fontSize: 11, color: Colors.white)),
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
      ],
    );
  }

  Widget _buildCoverContent(Game game, AppProvider provider) {
    final path = game.coverImage;
    if (path.isNotEmpty && !path.endsWith('.svg')) {
      return NebulaImage(
        path,
        fit: BoxFit.cover,
        remoteIp: provider.remotePcIp,
        remotePin: provider.remotePin,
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
        child: Text(
          game.name.substring(0, game.name.length > 3 ? 3 : game.name.length).toUpperCase(),
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  /// Returns an icon widget representing the game's launch platform.
  Widget _platformIcon(Game game) {
    switch (game.launchType) {
      case 'pc':
        return const Icon(Icons.computer, size: 16, color: Colors.white70);
      case 'steam':
        return const Icon(Icons.videogame_asset, size: 16, color: Colors.white70);
      case 'epic':
        return const Icon(Icons.bolt, size: 16, color: Colors.white70);
      case 'apk':
        return const Icon(Icons.android, size: 16, color: Colors.white70);
      case 'emulator':
        return const Icon(Icons.gamepad, size: 16, color: Colors.white70);
      default:
        return const SizedBox.shrink();
    }
  }
}
