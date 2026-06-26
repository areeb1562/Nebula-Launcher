import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../database/db_helper.dart';
import '../models/game.dart';
import '../services/launcher_service.dart';
import '../services/path_resolver.dart';

class NetworkService {
  static HttpServer? _server;
  static bool get isRunning => _server != null;

  static Future<void> startServer() async {
    if (_server != null) return;

    try {
      // Bind to port 2323 on all network interfaces
      _server = await HttpServer.bind(InternetAddress.anyIPv4, 2323, shared: true);
      debugPrint('[NetworkService] Server listening on port 2323');

      _server!.listen((HttpRequest request) async {
        // Enable CORS
        request.response.headers.add('Access-Control-Allow-Origin', '*');
        request.response.headers.add('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
        request.response.headers.add('Access-Control-Allow-Headers', 'Content-Type, X-PIN');

        if (request.method == 'OPTIONS') {
          request.response.statusCode = HttpStatus.ok;
          await request.response.close();
          return;
        }

        try {
          // 1. PIN Authentication check
          final pinFromHeader = request.headers.value('X-PIN');
          final pinFromQuery = request.uri.queryParameters['pin'];
          final clientPin = pinFromHeader ?? pinFromQuery;

          final settings = await DatabaseHelper.instance.getSettings();
          final correctPin = settings['remote_pin'] ?? '1234';

          if (clientPin != correctPin) {
            request.response.statusCode = HttpStatus.unauthorized;
            request.response.headers.contentType = ContentType.json;
            request.response.write(jsonEncode({'error': 'Unauthorized: Invalid PIN'}));
            await request.response.close();
            return;
          }

          // 2. Handle routes
          final path = request.uri.path;
          if (path == '/api/status') {
            await _handleStatus(request, settings);
          } else if (path == '/api/games') {
            await _handleGames(request);
          } else if (path == '/api/launch') {
            await _handleLaunch(request, settings);
          } else if (path == '/api/assets') {
            await _handleAssets(request);
          } else {
            request.response.statusCode = HttpStatus.notFound;
            request.response.write('Not Found');
            await request.response.close();
          }
        } catch (e) {
          debugPrint('[NetworkService] Error handling request: $e');
          request.response.statusCode = HttpStatus.internalServerError;
          request.response.write('Internal Server Error: $e');
          await request.response.close();
        }
      });
    } catch (e) {
      debugPrint('[NetworkService] Failed to start server: $e');
      _server = null;
    }
  }

  static Future<void> stopServer() async {
    if (_server != null) {
      await _server!.close(force: true);
      _server = null;
      debugPrint('[NetworkService] Server stopped');
    }
  }

  static Future<void> _handleStatus(HttpRequest request, Map<String, String> settings) async {
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.json;

    final response = {
      'status': 'ok',
      'profile_name': settings['profile_name'] ?? 'PLAYER ONE',
      'profile_image': settings['profile_image'] ?? 'assets/logos/logo.png',
      'is_game_running': LauncherService.instance.isRunning,
    };

    request.response.write(jsonEncode(response));
    await request.response.close();
  }

  static Future<void> _handleGames(HttpRequest request) async {
    request.response.statusCode = HttpStatus.ok;
    request.response.headers.contentType = ContentType.json;

    final games = await DatabaseHelper.instance.getGames();
    final gamesJson = games.map((g) => g.toMap()).toList();

    request.response.write(jsonEncode(gamesJson));
    await request.response.close();
  }

  static Future<void> _handleLaunch(HttpRequest request, Map<String, String> settings) async {
  // Debug logging for incoming launch request
  debugPrint('[NetworkService] Received ${request.method} request for ${request.uri.path}');
  request.headers.forEach((name, values) {
    debugPrint('[NetworkService] Header $name: ${values.join(', ')}');
  });
// Read and log request body for POST
  String requestBody = '';
  if (request.method == 'POST') {
    requestBody = await utf8.decoder.bind(request).join();
    debugPrint('[NetworkService] Request body: $requestBody');
    // No need to reset request stream; we'll use requestBody directly.
  }
  if (request.method != 'POST') {
      request.response.statusCode = HttpStatus.methodNotAllowed;
      await request.response.close();
      return;
    }

    final data = jsonDecode(requestBody) as Map<String, dynamic>;
    final gameId = data['id'] as int?;

    if (gameId == null) {
      request.response.statusCode = HttpStatus.badRequest;
      request.response.write(jsonEncode({'error': 'Missing game id'}));
      await request.response.close();
      return;
    }

    final games = await DatabaseHelper.instance.getGames();
    Game? foundGame;
    for (final g in games) {
      if (g.id == gameId) {
        foundGame = g;
        break;
      }
    }

    if (foundGame == null) {
      request.response.statusCode = HttpStatus.notFound;
      request.response.write(jsonEncode({'error': 'Game not found'}));
      await request.response.close();
      return;
    }

    try {
      // Launch asynchronously on PC so we don't block mobile response
      LauncherService.instance.launchGame(foundGame, settings);

      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode({'success': true, 'message': 'Launching ${foundGame.name}'}));
    } catch (e) {
      request.response.statusCode = HttpStatus.badRequest;
      request.response.write(jsonEncode({'error': e.toString()}));
    }
    await request.response.close();
  }

  static Future<void> _handleAssets(HttpRequest request) async {
    final assetPath = request.uri.queryParameters['path'];
    if (assetPath == null || assetPath.isEmpty) {
      request.response.statusCode = HttpStatus.badRequest;
      request.response.write('Missing path parameter');
      await request.response.close();
      return;
    }

    final file = PathResolver.resolve(assetPath);
    if (await file.exists()) {
      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.parse(_getMimeType(assetPath));
      await file.openRead().pipe(request.response);
    } else {
      request.response.statusCode = HttpStatus.notFound;
      request.response.write('File not found');
      await request.response.close();
    }
  }

  static String _getMimeType(String filePath) {
    final ext = filePath.toLowerCase();
    if (ext.endsWith('.png')) return 'image/png';
    if (ext.endsWith('.jpg') || ext.endsWith('.jpeg')) return 'image/jpeg';
    if (ext.endsWith('.gif')) return 'image/gif';
    if (ext.endsWith('.svg')) return 'image/svg+xml';
    return 'application/octet-stream';
  }

  static Future<List<String>> getLocalIPs() async {
    final List<String> ips = [];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          ips.add(addr.address);
        }
      }
    } catch (e) {
      debugPrint('[NetworkService] Error getting local IPs: $e');
    }
    return ips;
  }
}
