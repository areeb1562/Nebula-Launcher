import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../providers/app_provider.dart';
import '../models/game.dart';
import '../services/path_resolver.dart';
import '../widgets/nebula_image.dart';

class AddGameModal extends StatefulWidget {
  const AddGameModal({super.key});

  @override
  State<AddGameModal> createState() => _AddGameModalState();
}

class _AddGameModalState extends State<AddGameModal> {
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _nameController;
  late TextEditingController _developerController;
  late TextEditingController _descriptionController;
  late TextEditingController _executablePathController;
  late TextEditingController _emulatorPathController;
  late TextEditingController _packageNameController;

  String _launchType = 'pc';
  String _bgImage = '';
  String _coverImage = '';
  String _cardImage = '';
  String _logoImage = '';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _developerController = TextEditingController();
    _descriptionController = TextEditingController();
    _executablePathController = TextEditingController();
    _emulatorPathController = TextEditingController();
    _packageNameController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _developerController.dispose();
    _descriptionController.dispose();
    _executablePathController.dispose();
    _emulatorPathController.dispose();
    _packageNameController.dispose();
    super.dispose();
  }

  Future<String> _copyFileToLocalFolder(String sourcePath, String folderName) async {
    try {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      final targetFolder = Directory(p.join(exeDir, 'assets', folderName));

      if (!targetFolder.existsSync()) {
        targetFolder.createSync(recursive: true);
      }
      final filename = '${DateTime.now().millisecondsSinceEpoch}_${p.basename(sourcePath)}';
      final targetPath = p.join(targetFolder.path, filename);
      final file = File(sourcePath);
      if (file.existsSync()) {
        await file.copy(targetPath);
        return 'launcher_assets/$folderName/$filename';
      }
    } catch (e) {
      debugPrint('Failed to copy file: $e');
    }
    return sourcePath;
  }

  Future<void> _pickFile(TextEditingController controller, {bool exeOnly = false}) async {
    Provider.of<AppProvider>(context, listen: false).playSound('select');
    final result = await FilePicker.pickFiles(
      type: exeOnly ? FileType.custom : FileType.any,
      allowedExtensions: exeOnly ? ['exe', 'bat', 'lnk', 'cmd'] : null,
    );
    if (result != null && result.files.single.path != null) {
      setState(() {
        controller.text = result.files.single.path!;
      });
    }
  }

  Future<void> _pickImage(String type) async {
    Provider.of<AppProvider>(context, listen: false).playSound('select');
    final result = await FilePicker.pickFiles(type: FileType.image);
    if (result != null && result.files.single.path != null) {
      final copiedPath = await _copyFileToLocalFolder(result.files.single.path!, '${type}s');
      setState(() {
        if (type == 'background') _bgImage = copiedPath;
        else if (type == 'cover') _coverImage = copiedPath;
        else if (type == 'card') _cardImage = copiedPath;
        else if (type == 'logo') _logoImage = copiedPath;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppProvider>(context);

    return Positioned.fill(
      child: Stack(
        children: [
          // 1. Semi-transparent backdrop overlay with blur
          Positioned.fill(
            child: GestureDetector(
              onTap: () => provider.setAddModalOpen(false),
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                child: Container(
                  color: Colors.black.withOpacity(0.6),
                ),
              ),
            ),
          ),

          // 2. Slide-in add game panel on the right
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 420.0, end: 0.0),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
            builder: (context, slideOffset, child) {
              return Positioned(
                top: 0,
                bottom: 0,
                right: -slideOffset,
                width: 420,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Color(0xFA0B0F1A),
                    border: Border(
                      left: BorderSide(color: Colors.white10),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'ADD GAME TO LIBRARY',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                                color: Colors.white,
                              ),
                            ),
                            IconButton(
                              onPressed: () => provider.setAddModalOpen(false),
                              icon: const Icon(Icons.close, size: 20, color: const Color(0xFF64748B)),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1, color: Colors.white10),

                      // Form Content
                      Expanded(
                        child: Form(
                          key: _formKey,
                          child: ListView(
                            padding: const EdgeInsets.all(20),
                            children: [
                              // Game Name
                              _buildLabel('GAME NAME'),
                              _buildTextField(_nameController, requiredField: true),
                              const SizedBox(height: 16),

                              // Developer
                              _buildLabel('DEVELOPER'),
                              _buildTextField(_developerController),
                              const SizedBox(height: 16),

                              // Description
                              _buildLabel('DESCRIPTION'),
                              _buildTextField(_descriptionController, maxLines: 3),
                              const SizedBox(height: 16),

                              // Launch Type
                              _buildLabel('LAUNCH TYPE'),
                              _buildDropdown(),
                              const SizedBox(height: 16),

                              // Conditional fields depending on launch type
                              if (_launchType == 'pc') ...[
                                _buildLabel('EXECUTABLE PATH'),
                                _buildPathSelector(_executablePathController, exeOnly: true),
                              ] else if (_launchType == 'steam') ...[
                                _buildLabel('STEAM APP ID'),
                                _buildTextField(_executablePathController),
                              ] else if (_launchType == 'epic') ...[
                                _buildLabel('EPIC APP ID'),
                                _buildTextField(_executablePathController),
                              ] else if (_launchType == 'apk') ...[
                                _buildLabel('EMULATOR EXECUTABLE PATH'),
                                _buildPathSelector(_emulatorPathController, exeOnly: true),
                                const SizedBox(height: 16),
                                _buildLabel('ANDROID PACKAGE NAME'),
                                _buildTextField(_packageNameController),
                              ] else if (_launchType == 'emulator') ...[
                                _buildLabel('EMULATOR EXECUTABLE PATH'),
                                _buildPathSelector(_emulatorPathController, exeOnly: true),
                                const SizedBox(height: 16),
                                _buildLabel('ROM FILE PATH'),
                                _buildPathSelector(_executablePathController),
                              ],
                              const SizedBox(height: 24),

                              // Art selection
                              const Divider(color: Colors.white10),
                              const SizedBox(height: 12),
                              const Text(
                                'GAME ARTWORK',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white70,
                                  letterSpacing: 1.0,
                                ),
                              ),
                              const SizedBox(height: 16),

                              _buildArtPickerRow('Background (Hero)', 'background', _bgImage),
                              const SizedBox(height: 12),
                              _buildArtPickerRow('Cover (Wide Banner)', 'cover', _coverImage),
                              const SizedBox(height: 12),
                              _buildArtPickerRow('Card (Vertical Poster)', 'card', _cardImage),
                              const SizedBox(height: 12),
                              _buildArtPickerRow('Logo (Transparent PNG)', 'logo', _logoImage),
                              const SizedBox(height: 32),
                            ],
                          ),
                        ),
                      ),

                      // Footer buttons
                      const Divider(height: 1, color: Colors.white10),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          onPressed: () async {
                            if (_formKey.currentState!.validate()) {
                              final newGame = Game(
                                name: _nameController.text,
                                developer: _developerController.text,
                                description: _descriptionController.text,
                                launchType: _launchType,
                                executablePath: _executablePathController.text,
                                emulatorPath: _emulatorPathController.text,
                                packageName: _packageNameController.text,
                                backgroundImage: _bgImage,
                                coverImage: _coverImage,
                                cardImage: _cardImage,
                                logoImage: _logoImage,
                              );
                              await provider.addGame(newGame);
                              provider.setAddModalOpen(false);
                            }
                          },
                          child: const Text(
                            'ADD GAME',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.bold,
          color: const Color(0xFF64748B),
          letterSpacing: 1.0,
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, {bool requiredField = false, int maxLines = 1}) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      validator: requiredField
          ? (value) {
              if (value == null || value.trim().isEmpty) {
                return 'This field is required';
              }
              return null;
            }
          : null,
      style: const TextStyle(fontSize: 13, color: Colors.white),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.all(12),
        fillColor: const Color(0xFF020617),
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.white12),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.blue),
        ),
        errorStyle: const TextStyle(fontSize: 10),
      ),
    );
  }

  Widget _buildDropdown() {
    return DropdownButtonFormField<String>(
      value: _launchType,
      dropdownColor: const Color(0xFF0F172A),
      style: const TextStyle(fontSize: 13, color: Colors.white),
      decoration: InputDecoration(
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        fillColor: const Color(0xFF020617),
        filled: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Colors.white12),
        ),
      ),
      items: const [
        DropdownMenuItem(value: 'pc', child: Text('Standard PC Executable')),
        DropdownMenuItem(value: 'steam', child: Text('Steam Game')),
        DropdownMenuItem(value: 'epic', child: Text('Epic Games Launcher')),
        DropdownMenuItem(value: 'apk', child: Text('Android APK (Emulator)')),
        DropdownMenuItem(value: 'emulator', child: Text('Retro Console ROM')),
      ],
      onChanged: (val) {
        if (val != null) {
          setState(() {
            _launchType = val;
          });
        }
      },
    );
  }

  Widget _buildPathSelector(TextEditingController controller, {bool exeOnly = false}) {
    return Row(
      children: [
        Expanded(
          child: _buildTextField(controller),
        ),
        const SizedBox(width: 8),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white.withOpacity(0.08),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: () => _pickFile(controller, exeOnly: exeOnly),
          child: const Text('Browse', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildArtPickerRow(String label, String type, String currentPath) {
    return Row(
      children: [
        // Preview thumbnail
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Colors.black38,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Colors.white10),
          ),
          clipBehavior: Clip.antiAlias,
          child: currentPath.isNotEmpty
              ? NebulaImage(
                  currentPath,
                  fit: BoxFit.cover,
                  remoteIp: Provider.of<AppProvider>(context, listen: false).remotePcIp,
                  remotePin: Provider.of<AppProvider>(context, listen: false).remotePin,
                )
              : const Center(child: Icon(Icons.image, size: 16, color: const Color(0xFF64748B))),
        ),
        const SizedBox(width: 12),
        // Label & picker button
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 11, color: const Color(0xFF64748B)),
              ),
              const SizedBox(height: 4),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue.withOpacity(0.1),
                  foregroundColor: Colors.blue,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                onPressed: () => _pickImage(type),
                child: const Text('Choose Image', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
