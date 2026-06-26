import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/path_resolver.dart';
import '../services/network_service.dart';
import '../widgets/nebula_image.dart';

class ProfileDrawer extends StatefulWidget {
  const ProfileDrawer({super.key});

  @override
  State<ProfileDrawer> createState() => _ProfileDrawerState();
}

class _ProfileDrawerState extends State<ProfileDrawer> {
  late TextEditingController _nameController;
  late TextEditingController _ipController;
  late TextEditingController _pinController;
  late TextEditingController _pcPinController;
  String _currentAvatar = '';
  List<String> _localIps = [];
  bool _isConnecting = false;
  String? _connectionError;

  @override
  void initState() {
    super.initState();
    final provider = Provider.of<AppProvider>(context, listen: false);
    _nameController = TextEditingController(text: provider.profileName);
    _ipController = TextEditingController(text: provider.remotePcIp);
    _pinController = TextEditingController(text: provider.remotePin);
    _pcPinController = TextEditingController(text: provider.settings['remote_pin'] ?? '1234');
    _currentAvatar = provider.profileImage;

    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      _loadServerInfo(provider);
    }
  }

  Future<void> _loadServerInfo(AppProvider provider) async {
    final ips = await NetworkService.getLocalIPs();
    setState(() {
      _localIps = ips;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _ipController.dispose();
    _pinController.dispose();
    _pcPinController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar(AppProvider provider) async {
    final result = await FilePicker.pickFiles(type: FileType.image);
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
    final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;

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
                      provider.isRemoteMode ? provider.profileImage : _currentAvatar,
                      fit: BoxFit.cover,
                      remoteIp: provider.remotePcIp,
                      remotePin: provider.remotePin,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Desktop-only Profile Editing Form
              if (isDesktop) ...[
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
              ],

              // Mobile-only Remote Sync Configuration
              if (!isDesktop) ...[
                const Text(
                  'MOBILE REMOTE CONNECTION',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white70,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 14),
                
                if (provider.isRemoteMode) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: provider.isConnected ? const Color(0x1510B981) : const Color(0x15EF4444),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: provider.isConnected ? Colors.green.withOpacity(0.3) : Colors.red.withOpacity(0.3)
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              provider.isConnected ? Icons.check_circle : Icons.error,
                              color: provider.isConnected ? Colors.green : Colors.red,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              provider.isConnected ? 'Connected to PC Launcher' : 'Disconnected from PC',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: provider.isConnected ? Colors.green : Colors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Host IP: ${provider.remotePcIp}',
                          style: const TextStyle(fontSize: 11, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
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
                    onPressed: () async {
                      provider.playSound('select');
                      await provider.disconnectFromPC();
                      _ipController.clear();
                      _pinController.clear();
                      setState(() {
                        _connectionError = null;
                      });
                    },
                    icon: const Icon(Icons.link_off, size: 16),
                    label: const Text('DISCONNECT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ] else ...[

                  
                  // PIN Input
                  const Text(
                    'CONNECTION PIN',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _pinController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                    maxLength: 4,
                    decoration: InputDecoration(
                      isDense: true,
                      counterText: '',
                      hintText: '4-digit PIN',
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      fillColor: const Color(0xFF020617),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: Colors.white24),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  if (_connectionError != null) ...[
                    Text(
                      _connectionError!,
                      style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                  ],
                  
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: _isConnecting
                        ? null
                        : () async {
                            provider.playSound('select');
                            setState(() {
                              _isConnecting = true;
                              _connectionError = null;
                            });
                            try {
                              await provider.connectToPC(_ipController.text, _pinController.text);
                              provider.setProfileDrawerOpen(false);
                            } catch (e) {
                              setState(() {
                                _connectionError = e.toString().replaceAll('Exception: ', '');
                              });
                            } finally {
                              setState(() {
                                _isConnecting = false;
                              });
                            }
                          },
                    child: _isConnecting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('CONNECT TO PC', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
                const SizedBox(height: 12),
                const Divider(color: Colors.white10),
                const SizedBox(height: 12),
              ],

              // Desktop-only Server Info Section
              if (isDesktop) ...[
                const Text(
                  'MOBILE REMOTE SERVER',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: Colors.white70,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 10),
                if (_localIps.isEmpty)
                  const Text('Searching local IPs...', style: TextStyle(fontSize: 11, color: Colors.white38))
                else
                  ..._localIps.map((ip) => Padding(
                        padding: const EdgeInsets.only(bottom: 10.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PC IP ADDRESS (READ ONLY)',
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              key: ValueKey('ip_$ip'),
                              initialValue: ip,
                              readOnly: true,
                              style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: Colors.white70),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                fillColor: const Color(0xFF020617),
                                filled: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: const BorderSide(color: Colors.white10),
                                ),
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.copy, size: 14, color: Colors.white38),
                                  tooltip: 'Copy IP',
                                  onPressed: () {
                                    Clipboard.setData(ClipboardData(text: ip));
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: const Color(0xFF1E293B),
                                        behavior: SnackBarBehavior.floating,
                                        content: Text('IP address $ip copied to clipboard', style: const TextStyle(color: Colors.white)),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      )),
                const SizedBox(height: 4),
                const Text(
                  'CONNECTION PIN (EDITABLE)',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _pcPinController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 4,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Colors.amber,
                    letterSpacing: 2.0,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    fillColor: const Color(0xFF020617),
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Colors.white24),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: Colors.amber),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Divider(color: Colors.white10),
                const SizedBox(height: 12),
              ],

              // Clean storage button (Desktop only)
              if (isDesktop) ...[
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
              ],

              // Fullscreen Toggle (Desktop only)
              if (isDesktop) ...[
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
                const SizedBox(height: 8),
                const Divider(color: Colors.white10),
                const SizedBox(height: 12),
              ],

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

              // Action buttons (Desktop only)
              if (isDesktop)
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
                        await provider.updateSetting('remote_pin', _pcPinController.text.trim());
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
