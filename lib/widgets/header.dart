import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import '../providers/app_provider.dart';
import '../services/path_resolver.dart';
import '../widgets/nebula_image.dart';

class HeaderWidget extends StatefulWidget {
  const HeaderWidget({super.key});

  @override
  _HeaderWidgetState createState() => _HeaderWidgetState();
}

class _HeaderWidgetState extends State<HeaderWidget> {
  bool _isEditingName = false;
  late TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);
    final isMobile = Platform.isAndroid || Platform.isIOS;

    return Container(
      height: isMobile ? 56 : 88,
      padding: isMobile 
          ? const EdgeInsets.symmetric(horizontal: 16) 
          : const EdgeInsets.only(top: 24, left: 56, right: 56),
      decoration: BoxDecoration(
        gradient: isMobile
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.65),
                  Colors.black.withOpacity(0.3),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Left Side: Logo & App Name
          Container(
            padding: isMobile 
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 6) 
                : EdgeInsets.zero,
            decoration: isMobile 
                ? BoxDecoration(
                    color: Colors.black,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  )
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: isMobile ? 20 : 32,
                  height: isMobile ? 20 : 32,
                  child: Image.asset(
                    'assets/logos/logo.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) {
                      // Fallback if logo.png is not loaded
                      return const Icon(Icons.rocket_launch, size: 16, color: Colors.blue);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'LAUNCHER',
                  style: TextStyle(
                    fontFamily: 'Outfit',
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 2.0,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          // Right Side: Profile Widget
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => provider.setProfileDrawerOpen(true),
              child: Container(
                padding: isMobile
                    ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                    : const EdgeInsets.only(left: 18, right: 14, top: 8, bottom: 8),
                decoration: BoxDecoration(
                  color: isMobile ? Colors.black : const Color(0x80000000),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x26000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Profile Name
                     Padding(
                       padding: const EdgeInsets.only(left: 4.0, right: 12.0),
                       child: Column(
                         mainAxisSize: MainAxisSize.min,
                         mainAxisAlignment: MainAxisAlignment.center,
                         crossAxisAlignment: CrossAxisAlignment.end,
                         children: [
                           Row(
                             children: [
                               Text(
                                 provider.profileName,
                                 style: const TextStyle(
                                   fontSize: 12,
                                   fontWeight: FontWeight.normal,
                                   letterSpacing: 1.0,
                                   color: Colors.white,
                                 ),
                               ),
                             ],
                           ),
                         ],
                       ),
                     ),
                    // Avatar image or default icon
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0x331E293B),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white10),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: provider.profileImage.isNotEmpty
                          ? NebulaImage(
                              provider.profileImage,
                              fit: BoxFit.cover,
                              remoteIp: provider.remotePcIp,
                              remotePin: provider.remotePin,
                            )
                          : const Center(
                              child: Icon(
                                Icons.person,
                                size: 16,
                                color: Color(0xFF64748B),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showProfileDialog(BuildContext context, AppProvider provider) {
    String currentName = provider.profileName;
    String currentAvatar = provider.profileImage;
    final nameController = TextEditingController(text: currentName);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Consumer<AppProvider>(
          builder: (context, provider, child) {
            return StatefulBuilder(
              builder: (context, setModalState) {
                return AlertDialog(
                  backgroundColor: const Color(0xFF0F172A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: Colors.white10),
                  ),
                  title: const Text(
                    'PROFILE CARD',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: Colors.white,
                    ),
                  ),
                  content: SizedBox(
                    width: 300,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // --- PROFILE ID CARD ---
                        Center(
                          child: Container(
                            width: 96,
                            height: 96,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0x19FFFFFF),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white.withOpacity(0.1)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                // Avatar Image on Top
                                Container(
                                  width: 92,
                                  height: 92,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1E293B),
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.blue.withOpacity(0.4), width: 1.5),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.blue.withOpacity(0.1),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      )
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: currentAvatar.isNotEmpty
                                    ? NebulaImage(
                                        currentAvatar,
                                        fit: BoxFit.cover,
                                        remoteIp: provider.remotePcIp,
                                        remotePin: provider.remotePin,
                                      )
                                      : const Center(
                                          child: Icon(
                                            Icons.person,
                                            size: 40,
                                            color: Color(0xFF64748B),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Name Underneath
                        Text(
                          currentName.toUpperCase(),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Outfit',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.0,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Name Field Label
                        const Text(
                          'PROFILE NAME',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF64748B),
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: nameController,
                          onChanged: (val) {
                            setModalState(() {
                              currentName = val;
                            });
                          },
                          maxLength: 15,
                          autofocus: true,
                          style: const TextStyle(fontSize: 13, color: Colors.white),
                          decoration: InputDecoration(
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            counterText: '',
                            fillColor: const Color(0xFF020617),
                            filled: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Colors.white24),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: const BorderSide(color: Colors.blue),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Avatar Picker
                        const Text(
                          'AVATAR IMAGE',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF64748B),
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 6),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue.withOpacity(0.1),
                            foregroundColor: Colors.blue,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(color: Colors.blue.withOpacity(0.2)),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: () async {
                            final result = await FilePicker.pickFiles(
                              type: FileType.image,
                            );
                            if (result != null && result.files.single.path != null) {
                              try {
                                final exeDir = p.dirname(Platform.resolvedExecutable);
                                final targetFolder = Directory(p.join(exeDir, 'assets', 'avatars'));
                                if (!targetFolder.existsSync()) {
                                  targetFolder.createSync(recursive: true);
                                }
                                final filename = 'avatar_${DateTime.now().millisecondsSinceEpoch}${p.extension(result.files.single.path!)}';
                                final targetPath = p.join(targetFolder.path, filename);
                                await File(result.files.single.path!).copy(targetPath);
                                setModalState(() {
                                  currentAvatar = 'launcher_assets/avatars/$filename';
                                });
                              } catch (e) {
                                debugPrint('Failed to copy profile image: $e');
                                setModalState(() {
                                  currentAvatar = result.files.single.path!;
                                });
                              }
                            }
                          },
                          icon: const Icon(Icons.image_search, size: 14),
                          label: const Text(
                            'CHOOSE AVATAR',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Divider(color: Colors.white10),
                        const SizedBox(height: 12),

                        // Storage Maintenance Section
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626), // Solid Red (red-600)
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          onPressed: () async {
                            final deleted = await provider.cleanupOrphanImages();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  backgroundColor: const Color(0xFF0F172A),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                    side: const BorderSide(color: Colors.redAccent, width: 1),
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                  content: Text(
                                    'Cleared $deleted unused images from launcher assets.',
                                    style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              );
                            }
                          },
                          icon: const Icon(Icons.delete_sweep, size: 16),
                          label: const Text(
                            'CLEAN STORAGE',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.normal,
                              letterSpacing: 1.0,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () {
                        nameController.dispose();
                        Navigator.of(context).pop();
                      },
                      child: const Text('CANCEL', style: TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () async {
                        await provider.updateSetting('profile_name', currentName);
                        await provider.updateSetting('profile_image', currentAvatar);
                        nameController.dispose();
                        if (context.mounted) {
                          Navigator.of(context).pop();
                        }
                      },
                      child: const Text('DONE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
