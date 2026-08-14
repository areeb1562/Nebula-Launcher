import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'database/db_helper.dart';
import 'providers/app_provider.dart';
import 'screens/main_screen.dart';
import 'services/path_resolver.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize application support directory for persistent user assets
  try {
    final appSupport = await getApplicationSupportDirectory();
    PathResolver.appSupportDir = appSupport.path;
  } catch (e) {
    debugPrint('Failed to get application support directory: $e');
  }
  
  // Limit global image cache to conserve RAM (Max 20 images, 25 MB).
  // Images are decoded at display-pixel size (cacheWidth/cacheHeight hints),
  // so 25 MB is more than enough to cache everything visible on screen.
  PaintingBinding.instance.imageCache.maximumSize = 20;
  PaintingBinding.instance.imageCache.maximumSizeBytes = 25 * 1024 * 1024;
  
  // Trigger DB opening to ensure FFI works and database initializes
  await DatabaseHelper.instance.database;

  // Lock orientation to portrait and hide navigation/status bars on mobile devices
  if (Platform.isAndroid || Platform.isIOS) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppProvider(),
      child: const NebulaLauncherApp(),
    ),
  );
}

class NebulaLauncherApp extends StatelessWidget {
  const NebulaLauncherApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nebula Launcher',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF05070C),
        primaryColor: const Color(0xFF3B82F6),
        fontFamily: 'Outfit',
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Color(0xFFE2E8F0)),
          bodyMedium: TextStyle(color: Color(0xFF94A3B8)),
        ),
      ),
      home: const MainScreen(),
    );
  }
}
