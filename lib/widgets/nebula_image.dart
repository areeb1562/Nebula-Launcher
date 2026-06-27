import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../services/path_resolver.dart';

class NebulaImage extends StatelessWidget {
  final String path;
  final BoxFit fit;
  final Alignment alignment;
  final int? cacheWidth;
  final int? cacheHeight;

  const NebulaImage(
    this.path, {
    super.key,
    required this.fit,
    this.alignment = Alignment.center,
    this.cacheWidth,
    this.cacheHeight,
  });

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) {
      return Container(color: const Color(0xFF05070C));
    }

    if (path.startsWith('assets/')) {
      if (path.endsWith('.svg')) {
        return SvgPicture.asset(
          path,
          fit: fit,
          alignment: alignment,
        );
      }
      return Image.asset(
        path,
        fit: fit,
        alignment: alignment,
        gaplessPlayback: true,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
      );
    }

    final file = PathResolver.resolve(path);
    if (file.existsSync()) {
      return Image.file(
        file,
        fit: fit,
        alignment: alignment,
        gaplessPlayback: true,
        cacheWidth: cacheWidth,
        cacheHeight: cacheHeight,
      );
    }

    return Container(color: const Color(0xFF05070C));
  }
}
