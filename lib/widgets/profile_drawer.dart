import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../widgets/nebula_image.dart';
import '../services/path_resolver.dart';

class ProfileDrawer extends StatefulWidget {
  const ProfileDrawer({super.key});

  @override
  State<ProfileDrawer> createState() => _ProfileDrawerState();
}

class _ProfileDrawerState extends State<ProfileDrawer> {
  late TextEditingController _nameController;
  String _currentAvatar = '';

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<AppProvider>(context, listen: false);
    _nameController = TextEditingController(text: provider.profileName);
    _currentAvatar = provider.profileImage;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar(AppProvider provider) async {
    final result = await FilePicker.pickFiles(type: FileType.image);
    if (result != null && result.files.single.path != null) {
      try {
        final baseDir = PathResolver.appSupportDir.isNotEmpty
            ? PathResolver.appSupportDir
            : p.dirname(Platform.resolvedExecutable);
        final targetFolder = Directory(p.join(baseDir, 'assets', 'avatars'));
        if (!targetFolder.existsSync()) {
          targetFolder.createSync(recursive: true);
        }
        final filename = 'avatar_${DateTime.now().millisecondsSinceEpoch}${p.extension(result.files.single.path!)}';
        final targetPath = p.join(targetFolder.path, filename);
        await File(result.files.single.path!).copy(targetPath);
        setState(() {
          _currentAvatar = 'launcher_assets/avatars/$filename';
        });
      } catch (e) {
        debugPrint('Failed to copy profile image: $e');
        setState(() {
          _currentAvatar = result.files.single.path!;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);

    return Container(
      width: 320,
      color: const Color(0xFF0F172A),
      padding: const EdgeInsets.all(16),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header with close icon
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'PROFILE CARD',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: Colors.white,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
                    onPressed: () => provider.setProfileDrawerOpen(false),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              
              // Avatar display
              Center(
                child: Container(
                  width: 128,
                  height: 128,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0x19FFFFFF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: NebulaImage(
                      _currentAvatar,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Name field label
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
                controller: _nameController,
                style: const TextStyle(fontSize: 13, color: Colors.white),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
              
              // Avatar picker button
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
                onPressed: () => _pickAvatar(provider),
                icon: const Icon(Icons.image_search, size: 14),
                label: const Text('CHOOSE AVATAR', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 12),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),

              // Clean storage button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFDC2626),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () async {
                  provider.playSound('select');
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
                        content: Text('Cleared $deleted unused images from launcher assets.', style: const TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.delete_sweep, size: 16),
                label: const Text('CLEAN STORAGE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
              ),
              const SizedBox(height: 12),

              // Fullscreen Toggle
              SwitchListTile(
                title: const Text(
                  'FULLSCREEN MODE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    color: Colors.white,
                  ),
                ),
                value: provider.settings['fullscreen_mode'] == 'true',
                onChanged: (bool value) async {
                  provider.playSound('select');
                  await provider.updateSetting('fullscreen_mode', value ? 'true' : 'false');
                  try {
                    const platform = MethodChannel('com.nebula.launcher/window');
                    await platform.invokeMethod('setFullscreen', value);
                  } catch (e) {
                    debugPrint('Failed to set fullscreen: $e');
                  }
                },
                activeColor: Colors.blue,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 4),

              // Low Performance Mode Toggle
              SwitchListTile(
                title: const Text(
                  'PERFORMANCE MODE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    color: Colors.white,
                  ),
                ),
                subtitle: const Text(
                  'Reduces RAM and GPU usage by disabling heavy blurs and downscaling images.',
                  style: TextStyle(
                    fontSize: 9,
                    color: Color(0xFF64748B),
                  ),
                ),
                value: provider.settings['low_performance_mode'] == 'true',
                onChanged: (bool value) async {
                  provider.playSound('select');
                  await provider.updateSetting('low_performance_mode', value ? 'true' : 'false');
                },
                activeColor: Colors.blue,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 4),

              // Auto-Close on Launch Toggle
              SwitchListTile(
                title: const Text(
                  'AUTO-CLOSE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    color: Colors.white,
                  ),
                ),
                subtitle: const Text(
                  'Automatically closes the launcher 5 seconds after launching a game.',
                  style: TextStyle(
                    fontSize: 9,
                    color: Color(0xFF64748B),
                  ),
                ),
                value: provider.settings['close_on_launch'] == 'true',
                onChanged: (bool value) async {
                  provider.playSound('select');
                  await provider.updateSetting('close_on_launch', value ? 'true' : 'false');
                },
                activeColor: Colors.blue,
                contentPadding: EdgeInsets.zero,
              ),
              const SizedBox(height: 8),
              const Divider(color: Colors.white10),
              const SizedBox(height: 12),

              // Exit Launcher Button
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E293B),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: const BorderSide(color: Colors.white10),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: () {
                  exit(0);
                },
                icon: const Icon(Icons.power_settings_new, size: 16, color: Colors.redAccent),
                label: const Text(
                  'EXIT LAUNCHER',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                ),
              ),
              const SizedBox(height: 20),

              // Action buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => provider.setProfileDrawerOpen(false),
                    child: const Text('CANCEL', style: TextStyle(color: Color(0xFF64748B), fontSize: 11)),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onPressed: () async {
                      await provider.updateSetting('profile_name', _nameController.text);
                      await provider.updateSetting('profile_image', _currentAvatar);
                      provider.setProfileDrawerOpen(false);
                    },
                    child: const Text('DONE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
