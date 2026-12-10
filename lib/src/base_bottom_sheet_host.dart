import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:screen_corner_radius/screen_corner_radius.dart';

import 'sheet_motion.dart';
import 'sheet_animated_size.dart';

import 'base_bottom_sheet_controller.dart';
import 'base_bottom_sheet_navigator.dart';
import 'base_bottom_sheet_style.dart';

class BaseBottomSheetHost<T> extends StatefulWidget {
  const BaseBottomSheetHost({
    super.key,
    required this.controller,
    required this.useSafeArea,
    required this.maxExtent,
    this.glassSurface = false,
    required this.surfaceKey,
    required this.enableDrag,
  });

  final BaseBottomSheetController<T> controller;
  final bool useSafeArea;
  final double maxExtent;
  final bool glassSurface;
  final GlobalKey surfaceKey;
  final bool enableDrag;

  @override
  State<BaseBottomSheetHost<T>> createState() => _BaseBottomSheetHostState<T>();
}

class _BaseBottomSheetHostState<T> extends State<BaseBottomSheetHost<T>>
    with SingleTickerProviderStateMixin {
  ScreenRadius? _screenRadius;
  Size? _screenSize;
  int _radiusRequest = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final size = MediaQuery.sizeOf(context);
    if (_screenSize == size) return;
    _screenSize = size;
    _loadRadii();
  }

  Future<void> _loadRadii() async {
    final request = ++_radiusRequest;
    ScreenRadius? radius;
    try {
      radius = await ScreenCornerRadius.get();
    } on MissingPluginException {
      // Keep the default radius when the platform plugin is unavailable.
    } on PlatformException {
      // An unavailable native value should not prevent opening a sheet.
    }
    if (!mounted || request != _radiusRequest) return;
    setState(() => _screenRadius = radius);
  }

  @override
  Widget build(BuildContext context) {
    return BaseBottomSheetScope(
      controller: widget.controller,
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) => PopScope<T>(
          canPop:
              !widget.controller.canPop &&
              widget.controller.dismissible &&
              widget.controller.active.backHandler == null &&
              !widget.controller.isDismissalLocked,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop &&
                (widget.controller.canPop || widget.controller.dismissible)) {
              widget.controller.handleBack();
            }
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The route subtracts the keyboard and consumes its inset.
              final padding = MediaQuery.paddingOf(context);
              final top = widget.useSafeArea ? padding.top : 0.0;
              // The glass transition already applies its top SafeArea and
              // minimum 5% gap. Do not reserve that space a second time.
              final topMargin = widget.glassSurface
                  ? 0.0
                  : BaseBottomSheetStyle.topMargin;
              final available = math.max(
                0.0,
                math.min(
                  constraints.maxHeight * widget.maxExtent,
                  constraints.maxHeight - top - topMargin,
                ),
              );
              const margin = BaseBottomSheetStyle.outerMargin;
              final left = widget.useSafeArea
                  ? math.max(margin, padding.left)
                  : margin;
              final right = widget.useSafeArea
                  ? math.max(margin, padding.right)
                  : margin;
              final width = math.max(0.0, constraints.maxWidth - left - right);
              final borderRadius = BaseBottomSheetStyle.floatingRadius(
                topRadius: BaseBottomSheetStyle.topRadius,
                width: width,
                deviceBottomLeft: _screenRadius?.bottomLeft,
                deviceBottomRight: _screenRadius?.bottomRight,
              );
              final keyboardInset = SheetKeyboardViewport.of(context);
              final keyboardFraction =
                  (keyboardInset /
                          math.min(
                            200.0,
                            MediaQuery.sizeOf(context).height * 0.3,
                          ))
                      .clamp(0.0, 1.0);
              final keyboardProgress =
                  keyboardFraction *
                  keyboardFraction *
                  (3 - 2 * keyboardFraction);
              return ConstrainedBox(
                constraints: BoxConstraints(maxHeight: available),
                child: SheetAnimatedSize(
                  key: widget.surfaceKey,
                  vsync: this,
                  duration: SheetMotion.resolve(
                    context,
                    SheetMotion.emphasized,
                  ),
                  color: BaseBottomSheetStyle.surface(context),
                  floatingRadius: borderRadius,
                  glassSurface: widget.glassSurface,
                  pageIdentity: widget.controller.active.key,
                  onDismiss: widget.controller.requestDismiss,
                  keyboardProgress: keyboardProgress,
                  safeInsets: EdgeInsets.only(
                    left: widget.useSafeArea ? padding.left : 0,
                    right: widget.useSafeArea ? padding.right : 0,
                    bottom:
                        !widget.glassSurface &&
                            widget.useSafeArea &&
                            keyboardInset == 0
                        ? padding.bottom
                        : 0,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: MediaQuery.removePadding(
                      context: context,
                      removeTop: widget.useSafeArea,
                      removeLeft: widget.useSafeArea,
                      removeRight: widget.useSafeArea,
                      removeBottom: widget.useSafeArea,
                      child: SheetDragScope(
                        surfaceKey: widget.surfaceKey,
                        enabled:
                            widget.enableDrag &&
                            widget.controller.dismissible &&
                            !widget.controller.isDismissalLocked,
                        child: BaseBottomSheetNavigator(
                          controller: widget.controller,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
