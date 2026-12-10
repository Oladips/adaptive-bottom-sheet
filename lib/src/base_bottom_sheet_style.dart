import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Shared dimensions and Material theme defaults for the sheet surface.
abstract final class BaseBottomSheetStyle {
  static const padding = EdgeInsets.symmetric(horizontal: 16);
  static const topMargin = 16.0;
  static const outerMargin = 8.0;
  static const bottomGap = 8.0;
  static const topRadius = 36.0;
  // Compact cards retain their frame; the final third of expansion smoothly
  // joins the screen edges. Finish before the height cap to avoid a final snap.
  static const morphStart = 0.60;
  static const morphEnd = 0.95;
  static const fallbackRadius = 24.0;

  static BorderRadius floatingRadius({
    required double topRadius,
    required double width,
    double? deviceBottomLeft,
    double? deviceBottomRight,
  }) {
    double bottom(double? deviceRadius) {
      final radius = deviceRadius != null && deviceRadius.isFinite
          ? math.max(fallbackRadius, deviceRadius - outerMargin)
          : fallbackRadius;
      return radius.clamp(0.0, math.max(0.0, width / 2));
    }

    return BorderRadius.only(
      topLeft: Radius.circular(topRadius),
      topRight: Radius.circular(topRadius),
      bottomLeft: Radius.circular(bottom(deviceBottomLeft)),
      bottomRight: Radius.circular(bottom(deviceBottomRight)),
    );
  }

  static const radius = BorderRadius.vertical(top: .circular(topRadius));
  static const handleSize = Size(60, 5);
  static const handleRadius = BorderRadius.all(.circular(3));
  static const pageTravel = 16.0;
  // The route/host safe area already bounds tall pages below the status bar.
  static const maxExtent = 1.0;
  static const barrier = Colors.black54;

  static Color surface(BuildContext context) {
    final theme = Theme.of(context);
    return theme.bottomSheetTheme.modalBackgroundColor ??
        theme.bottomSheetTheme.backgroundColor ??
        theme.colorScheme.surface;
  }

  static Color handle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.bottomSheetTheme.dragHandleColor ??
        theme.colorScheme.outlineVariant;
  }
}
