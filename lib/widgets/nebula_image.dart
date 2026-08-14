import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/path_resolver.dart';

/// A memory-efficient image widget that automatically down-samples the decoded
/// pixel buffer to the widget's display size (device-pixel-aware).
///
/// Flutter's [Image] widget decodes files at their native resolution by default,
/// even when displayed at a tiny fraction of that size.  For full-screen
/// wallpapers and large game assets this balloons RAM by 3-5×.  Passing
/// [cacheWidth]/[cacheHeight] tells the engine to decode only the pixels
/// that the widget actually needs, with zero visual quality loss.
///
/// When [cacheWidth] and [cacheHeight] are both null this widget reads the
/// widget's own [BoxConstraints] and the device pixel ratio from [MediaQuery]
/// to derive the correct decode size automatically.
class NebulaImage extends StatelessWidget {
  final String path;
  final BoxFit fit;
  final Alignment alignment;

  /// Override the horizontal decode budget in physical pixels.
  /// Leave null to auto-derive from the layout constraints.
  final int? cacheWidth;

  /// Override the vertical decode budget in physical pixels.
  /// Leave null to auto-derive from the layout constraints.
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

    final provider = Provider.of<AppProvider>(context);
    Widget imageWidget;

    if (path.startsWith('assets/')) {
      if (path.endsWith('.svg')) {
        imageWidget = SvgPicture.asset(
          path,
          fit: fit,
          alignment: alignment,
        );
      } else {
        imageWidget = LayoutBuilder(
          builder: (context, constraints) {
            final (cw, ch) = _computeCacheDims(context, constraints);
            return Image.asset(
              path,
              fit: fit,
              alignment: alignment,
              gaplessPlayback: true,
              cacheWidth: cw,
              cacheHeight: ch,
            );
          },
        );
      }
    } else {
      final file = PathResolver.resolve(path);
      if (file.existsSync()) {
        imageWidget = LayoutBuilder(
          builder: (context, constraints) {
            final (cw, ch) = _computeCacheDims(context, constraints);
            return Image.file(
              file,
              fit: fit,
              alignment: alignment,
              gaplessPlayback: true,
              cacheWidth: cw,
              cacheHeight: ch,
            );
          },
        );
      } else {
        imageWidget = Container(color: const Color(0xFF05070C));
      }
    }

    return TickerMode(
      enabled: provider.isAppActive,
      child: imageWidget,
    );
  }

  /// Returns (cacheWidth, cacheHeight) in physical pixels.
  ///
  /// Only [cacheWidth] is derived from layout constraints — [cacheHeight] is
  /// intentionally left null so the Flutter image decoder scales the height
  /// proportionally to the image's **natural aspect ratio**.
  ///
  /// Supplying both width AND height forces the decoder to stretch/squash the
  /// image to the exact container dimensions regardless of the source aspect
  /// ratio, which makes logos and non-uniform artwork look distorted.
  (int?, int?) _computeCacheDims(BuildContext context, BoxConstraints constraints) {
    // Honour explicit caller overrides first.
    if (cacheWidth != null || cacheHeight != null) {
      return (cacheWidth, cacheHeight);
    }

    final dpr = MediaQuery.devicePixelRatioOf(context);
    final double w = constraints.maxWidth.isFinite ? constraints.maxWidth : 0;

    // Only constrain the width; height is derived from the image's own ratio.
    int? finalCw = w > 1 ? (w * dpr).round() : null;
    if (finalCw != null && finalCw > 2560) {
      finalCw = 2560;
    }

    return (finalCw, null);
  }
}
