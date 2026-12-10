import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';

import 'base_bottom_sheet_style.dart';

/// One layout animation owns the height, margins and painted shape. Geometry
/// follows the displayed height, rather than starting a second margin animation
/// after a page has been measured. There are no post-frame measurements.
class SheetAnimatedSize extends SingleChildRenderObjectWidget {
  const SheetAnimatedSize({
    super.key,
    required this.vsync,
    required this.duration,
    required this.color,
    required this.floatingRadius,
    required this.safeInsets,
    required this.keyboardProgress,
    required this.glassSurface,
    required this.pageIdentity,
    required this.onDismiss,
    required super.child,
  });

  final TickerProvider vsync;
  final Duration duration;
  final Color color;
  final BorderRadius floatingRadius;
  final EdgeInsets safeInsets;
  final double keyboardProgress;
  final bool glassSurface;
  final Object pageIdentity;
  final VoidCallback onDismiss;

  @override
  RenderSheetAnimatedSize createRenderObject(BuildContext context) =>
      RenderSheetAnimatedSize(this);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderSheetAnimatedSize renderObject,
  ) => renderObject.update(this);
}

class RenderSheetAnimatedSize extends RenderShiftedBox {
  RenderSheetAnimatedSize(SheetAnimatedSize widget)
    : _widget = widget,
      super(null) {
    _controller = AnimationController.unbounded(vsync: widget.vsync)
      ..addListener(() {
        if (!_layingOut) markNeedsLayout();
      });
  }

  // Critically damped: a soft landing without bouncing text or edges. Retarget
  // with the current velocity so rapid push/pop and live reflow stay continuous.
  static const _spring = SpringDescription(
    mass: 1,
    stiffness: 400,
    damping: 40,
  );
  late final AnimationController _controller;
  SheetAnimatedSize _widget;
  BoxConstraints? _previousConstraints;
  bool _layingOut = false;
  double? _target;
  double _lastExtent = 0;
  double _restingExtent = 0;
  double? _dragExtent;
  bool _expanded = false;

  void beginDrag() {
    if (_widget.keyboardProgress > 0) return;
    _controller.stop();
    _dragExtent = _controller.value;
  }

  void dragBy(double delta) {
    if (_dragExtent == null) return;
    _dragExtent = (_dragExtent! - delta).clamp(0.0, constraints.maxHeight);
    markNeedsLayout();
  }

  void endDrag(double velocity) {
    if (_dragExtent == null) return;
    final projected = (_dragExtent! - velocity * 0.2).clamp(
      0.0,
      constraints.maxHeight,
    );
    final points = [0.0, _restingExtent, constraints.maxHeight];
    final target = points.reduce(
      (a, b) => (a - projected).abs() < (b - projected).abs() ? a : b,
    );
    _dragExtent = null;
    if (target == 0) {
      _widget.onDismiss();
      return;
    }
    _expanded = target == constraints.maxHeight;
    markNeedsLayout();
  }

  /// Visible bounds exclude the transparent floating margins. Used for route
  /// hit testing as well as geometry regression tests.
  Rect get surfaceRect => _surfaceRect;
  Rect _surfaceRect = Rect.zero;
  ShapeBorder get shape => _shape;
  ShapeBorder _shape = const RoundedRectangleBorder();

  void update(SheetAnimatedSize widget) {
    if (!identical(widget.vsync, _widget.vsync)) {
      _controller.resync(widget.vsync);
    }
    if (widget.pageIdentity != _widget.pageIdentity) {
      _expanded = false;
      _dragExtent = null;
    }
    _widget = widget;
    markNeedsLayout();
  }

  double _expansion(double extent, double available) {
    if (available <= 0) return 1;
    final t =
        ((extent / available - BaseBottomSheetStyle.morphStart) /
                (BaseBottomSheetStyle.morphEnd -
                    BaseBottomSheetStyle.morphStart))
            .clamp(0.0, 1.0);
    // Smoothstep has zero slope at both ends: no visible corner or margin snap
    // when entering or leaving the floating range.
    return t * t * (3 - 2 * t);
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    _layingOut = true;
    final available = constraints.maxHeight;
    final safe = _widget.safeInsets;
    final viewportChanged = _previousConstraints != constraints;
    final followViewport = viewportChanged || _widget.keyboardProgress > 0;
    var extent = (_target == null ? 0.0 : _controller.value).clamp(
      0.0,
      available,
    );

    // A width change can reflow text. At most one corrective layout keeps the
    // final width and shape in the same frame, without a duplicate widget tree.
    for (var pass = 0; pass < 2; pass++) {
      final expansion = _expansion(extent, available);
      final floating = 1 - expansion;
      final left = math.max(
        safe.left,
        BaseBottomSheetStyle.outerMargin * floating,
      );
      final right = math.max(
        safe.right,
        BaseBottomSheetStyle.outerMargin * floating,
      );
      final gap = BaseBottomSheetStyle.bottomGap * floating;
      final width = math.max(0.0, constraints.maxWidth - left - right);
      final contentCap = math.max(0.0, available - safe.bottom - gap);
      child.layout(
        BoxConstraints(minWidth: width, maxWidth: width, maxHeight: contentCap),
        parentUsesSize: true,
      );
      final naturalExtent = (child.size.height + safe.bottom).clamp(
        0.0,
        available,
      );
      // A capped page fills the viewport, including the gap it is closing.
      final restingExtent = child.size.height >= contentCap - 0.01
          ? available
          : naturalExtent;
      _restingExtent = restingExtent;
      // The route already removes the keyboard from the available viewport.
      // Fitting content stays compact; capped and expanded pages fill it.
      final target = _dragExtent ?? (_expanded ? available : restingExtent);
      if (_target == null ||
          _dragExtent != null ||
          followViewport ||
          _widget.duration == Duration.zero) {
        _controller.stop();
        _controller.value = target;
        _target = target;
      } else if ((_target! - target).abs() > 0.1) {
        final velocity = _controller.velocity;
        _target = target;
        _controller.animateWith(
          SpringSimulation(
            _spring,
            _controller.value,
            target,
            velocity,
            tolerance: const Tolerance(distance: 0.01, velocity: 0.01),
          ),
        );
      }
      final nextExtent = _controller.value.clamp(0.0, available);
      if ((nextExtent - extent).abs() < 0.01) break;
      extent = nextExtent;
    }
    _previousConstraints = constraints;
    _lastExtent = extent;
    final expansion = _expansion(extent, available);
    final floating = 1 - expansion;
    final left = math.max(
      safe.left,
      BaseBottomSheetStyle.outerMargin * floating,
    );
    final right = math.max(
      safe.right,
      BaseBottomSheetStyle.outerMargin * floating,
    );
    final gap = BaseBottomSheetStyle.bottomGap * floating;
    final bottomOutside = safe.bottom * floating + gap;
    size = constraints.constrain(Size(constraints.maxWidth, extent + gap));
    _surfaceRect = Rect.fromLTRB(
      left,
      0,
      math.max(left, size.width - right),
      math.max(0.0, size.height - bottomOutside),
    );
    final radius = BorderRadius.lerp(
      _widget.floatingRadius,
      const BorderRadius.vertical(
        top: Radius.circular(BaseBottomSheetStyle.topRadius),
      ),
      expansion,
    )!;
    _shape = _widget.glassSurface
        ? RoundedSuperellipseBorder(borderRadius: radius)
        : RoundedRectangleBorder(borderRadius: radius);
    (child.parentData! as BoxParentData).offset = Offset(left, 0);
    _layingOut = false;
    markNeedsPaint();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    // The route does not use intrinsic sizing. Dry layout has no side effects.
    return constraints.constrain(Size(constraints.maxWidth, _lastExtent));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_surfaceRect.isEmpty) return;
    final path = _shape.getOuterPath(_surfaceRect.shift(offset));
    context.canvas.drawPath(path, Paint()..color = _widget.color);
    context.pushClipPath(
      needsCompositing,
      offset,
      _surfaceRect,
      _shape.getOuterPath(_surfaceRect),
      super.paint,
      clipBehavior: Clip.antiAlias,
    );
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!_shape.getOuterPath(_surfaceRect).contains(position)) return false;
    return super.hitTest(result, position: position);
  }

  @override
  bool hitTestSelf(Offset position) => true;

  @override
  Rect? describeApproximatePaintClip(RenderObject child) => _surfaceRect;

  @override
  void detach() {
    _controller.stop();
    super.detach();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_target != null && (_controller.value - _target!).abs() > 0.01) {
      _controller.animateWith(
        SpringSimulation(_spring, _controller.value, _target!, 0),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

/// The route consumes viewInsets for feature content. Preserve only the amount
/// needed by the shared surface to follow the platform keyboard animation.
class SheetKeyboardViewport extends InheritedWidget {
  const SheetKeyboardViewport({
    super.key,
    required this.inset,
    required super.child,
  });

  final double inset;

  static double of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<SheetKeyboardViewport>()
          ?.inset ??
      0;

  @override
  bool updateShouldNotify(SheetKeyboardViewport oldWidget) =>
      inset != oldWidget.inset;
}

/// Only the handle claims expansion gestures. Body scroll views retain the
/// route package's existing scroll/drag boundary coordination.
class SheetDragScope extends InheritedWidget {
  const SheetDragScope({
    super.key,
    required this.surfaceKey,
    required this.enabled,
    required super.child,
  });

  final GlobalKey surfaceKey;
  final bool enabled;

  static SheetDragScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SheetDragScope>();

  RenderSheetAnimatedSize? get surface =>
      surfaceKey.currentContext?.findRenderObject() as RenderSheetAnimatedSize?;

  @override
  bool updateShouldNotify(SheetDragScope oldWidget) =>
      enabled != oldWidget.enabled || surfaceKey != oldWidget.surfaceKey;
}
