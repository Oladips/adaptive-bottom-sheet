import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

import 'sheet_motion.dart';
import 'base_bottom_sheet_controller.dart';
import 'base_bottom_sheet_back_handler.dart';
import 'base_bottom_sheet_host.dart';
import 'base_bottom_sheet_style.dart';
import 'sheet_animated_size.dart';

abstract final class BaseBottomSheetService {
  /// Retained inactive pages must not trigger navigation or global overlays.
  static bool isActivePage(BuildContext context) =>
      SheetPageScope.maybeOf(context)?.isActive ?? true;
  static BaseBottomSheetController<T> of<T>(BuildContext context) =>
      BaseBottomSheetScope.of<T>(context);

  static BaseBottomSheetController<T>? maybeOf<T>(BuildContext context) =>
      BaseBottomSheetScope.maybeOf<T>(context);

  /// Presents content using BaseBottomSheetPage for the optional handle/header.
  /// [dismissible] locks all user dismissal when false. [dismissOnBarrierTap]
  /// and [enableDrag] independently control outside taps and drag dismissal.
  /// [showDragHandle] controls page handle visibility, not drag availability.
  static Future<T?> show<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool dismissible = true,
    bool enableDrag = true,
    bool dismissOnBarrierTap = true,
    bool showDragHandle = true,
    bool useSafeArea = true,
    bool useRootNavigator = false,
    double maxExtent = BaseBottomSheetStyle.maxExtent,
    RouteSettings? settings,
    Key? pageKey,
  }) {
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    return navigator.push<T>(
      createRoute<T>(
        context: context,
        builder: builder,
        dismissible: dismissible,
        enableDrag: enableDrag,
        dismissOnBarrierTap: dismissOnBarrierTap,
        showDragHandle: showDragHandle,
        useSafeArea: useSafeArea,
        useRootNavigator: useRootNavigator,
        maxExtent: maxExtent,
        settings: settings,
        pageKey: pageKey,
      ),
    );
  }

  /// Creates the same adaptive route for applications that own Navigator.push.
  /// Push on the navigator selected by [useRootNavigator].
  static PopupRoute<T> createRoute<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool dismissible = true,
    bool enableDrag = true,
    bool dismissOnBarrierTap = true,
    bool showDragHandle = true,
    bool useSafeArea = true,
    bool useRootNavigator = false,
    double maxExtent = BaseBottomSheetStyle.maxExtent,
    RouteSettings? settings,
    Key? pageKey,
  }) {
    if (!maxExtent.isFinite || maxExtent <= 0 || maxExtent > 1) {
      throw ArgumentError.value(maxExtent, 'maxExtent', 'Must be in (0, 1].');
    }
    final navigator = Navigator.of(context, rootNavigator: useRootNavigator);
    final controller = BaseBottomSheetController<T>(
      builder: builder,
      dismissible: dismissible,
      showDragHandle: showDragHandle,
      pageKey: pageKey,
    );
    final themes = InheritedTheme.capture(from: context, to: navigator.context);
    final isIOS = defaultTargetPlatform == .iOS;
    final motion = switch (MediaQuery.disableAnimationsOf(context)) {
      true => const Motion.none(),
      _ => const CupertinoMotion.smooth(
        duration: SheetMotion.standard,
        snapToEnd: true,
      ),
    };
    final label = MaterialLocalizations.of(context).modalBarrierDismissLabel;
    final barrierColor = Theme.of(context).bottomSheetTheme.modalBarrierColor;
    final surfaceKey = GlobalKey();
    final child = themes.wrap(
      BaseBottomSheetHost<T>(
        controller: controller,
        useSafeArea: useSafeArea,
        maxExtent: maxExtent,
        glassSurface: isIOS,
        surfaceKey: surfaceKey,
        enableDrag: enableDrag,
      ),
    );

    final PopupRoute<T> route = switch (isIOS) {
      true => _BaseGlassSheetRoute<T>(
        sheet: controller,
        settings: settings,
        draggable: enableDrag && dismissible,
        motion: motion,
        dismissalLabel: label,
        dismissOnBarrierTap: dismissOnBarrierTap,
        surfaceKey: surfaceKey,
        backgroundColor: Colors.transparent,
        barrierColor: barrierColor ?? const Color(0x26000000),
        child: child,
      ),
      _ => _BaseSheetRoute<T>(
        sheet: controller,
        settings: settings,
        draggable: enableDrag && dismissible,
        barrierDismissible: dismissible && dismissOnBarrierTap,
        barrierLabel: label,
        barrierColor: barrierColor ?? BaseBottomSheetStyle.barrier,
        motion: motion,
        child: child,
      ),
    };

    controller.dismissRoute = (result) {
      // Do not accidentally pop a route opened above this sheet.
      if (route.isCurrent) {
        navigator.pop<T>(result);
      } else if (route.isActive) {
        navigator.removeRoute<T>(route, result);
      }
    };
    return route;
  }
}

/// The package calls Navigator.pop on drag (bypassing PopScope). Keep policy
/// here as well. System back uses the host's PopScope; barrier closes the flow.
class _BaseSheetRoute<T> extends StupidSimpleSheetRoute<T>
    with _SheetRoutePolicy<T> {
  _BaseSheetRoute({
    required this.sheet,
    required super.child,
    required super.motion,
    required super.draggable,
    required super.barrierDismissible,
    required super.barrierLabel,
    required super.barrierColor,
    super.settings,
  }) : super(
         originateAboveBottomViewInset: true,
         clearBarrierImmediately: false,
       );

  @override
  final BaseBottomSheetController<T> sheet;

  @override
  bool get draggable => super.draggable && !sheet.isDismissalLocked;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => SheetKeyboardViewport(
    inset: MediaQuery.viewInsetsOf(context).bottom,
    child: super.buildTransitions(
      context,
      animation,
      secondaryAnimation,
      child,
    ),
  );
}

/// iOS glass presentation, sharing the same host and local navigation stack.
class _BaseGlassSheetRoute<T> extends StupidSimpleGlassSheetRoute<T>
    with _SheetRoutePolicy<T> {
  _BaseGlassSheetRoute({
    required this.sheet,
    required this.dismissalLabel,
    required this.dismissOnBarrierTap,
    required this.surfaceKey,
    required super.child,
    required super.motion,
    required super.draggable,
    required super.backgroundColor,
    required super.barrierColor,
    super.settings,
  }) : super(
         originateAboveBottomViewInset: true,
         clearBarrierImmediately: false,
       );

  @override
  final BaseBottomSheetController<T> sheet;
  final String dismissalLabel;
  final bool dismissOnBarrierTap;
  final GlobalKey surfaceKey;

  @override
  bool get draggable => super.draggable && !sheet.isDismissalLocked;

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      // Only another sheet should trigger the stacked-sheet scale transition.
      // Menus and dialogs also push routes, but leave this surface in place.
      nextRoute is StupidSimpleSheetTransitionMixin;

  @override
  bool get barrierDismissible => sheet.dismissible && dismissOnBarrierTap;

  @override
  String get barrierLabel => dismissalLabel;

  @override
  Widget buildContent(BuildContext context) => Builder(
    // Build beneath the base route's inset removal. The package's eager
    // removePadding wrapper otherwise restores the original keyboard inset.
    builder: (context) => MediaQuery.removePadding(
      context: context,
      removeTop: true,
      child: child,
    ),
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Align(
    alignment: Alignment.bottomCenter,
    // Alignment must surround the package detector, so gesture deltas are
    // normalized against the visible sheet height, not the entire viewport.
    child: super.buildPage(context, animation, secondaryAnimation),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // The glass route overrides the package's keyboard-aware transition.
    // Restore that contract here. The package overlay fills its bounds, so
    // its background is transparent and the bottom-aligned host owns the
    // content-sized surface. Glass motion and backdrop remain package-owned.
    return SheetKeyboardViewport(
      inset: MediaQuery.viewInsetsOf(context).bottom,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: _SheetHitRegion(
              surfaceKey: surfaceKey,
              child: super.buildTransitions(
                context,
                animation,
                secondaryAnimation,
                child,
              ),
            ),
          ),
          SizedBox(height: MediaQuery.viewInsetsOf(context).bottom),
        ],
      ),
    );
  }
}

/// Shared policy, independent of the platform's visual route implementation.
mixin _SheetRoutePolicy<T> on PopupRoute<T> {
  BaseBottomSheetController<T> get sheet;

  @override
  Widget buildModalBarrier() => Stack(
    children: [
      // Keep the package's animated barrier/blur and stacked-glass behavior.
      // One accessible interactive barrier below owns dismissal of the flow.
      ExcludeSemantics(child: IgnorePointer(child: super.buildModalBarrier())),
      Positioned.fill(
        child: ListenableBuilder(
          listenable: sheet,
          builder: (_, _) => ModalBarrier(
            dismissible: barrierDismissible && !sheet.isDismissalLocked,
            onDismiss: sheet.requestDismiss,
            semanticsLabel: barrierLabel,
          ),
        ),
      ),
    ],
  );

  @override
  bool didPop(T? result) {
    if ((!sheet.dismissible || sheet.isDismissalLocked) && !sheet.closing) {
      return false;
    }
    final popped = super.didPop(result);
    if (popped) sheet.didClose();
    return popped;
  }

  @override
  void didComplete(T? result) {
    sheet.didClose();
    super.didComplete(result);
  }

  @override
  void dispose() {
    sheet.dispose();
    super.dispose();
  }
}

/// The glass decoration hit-tests its transparent, full-height background.
/// Restrict it to the actual surface so outside taps reach the modal barrier.
/// This key is read only on pointer hit tests, never for layout or sizing.
class _SheetHitRegion extends SingleChildRenderObjectWidget {
  const _SheetHitRegion({required this.surfaceKey, required super.child});
  final GlobalKey surfaceKey;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSheetHitRegion(surfaceKey);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSheetHitRegion renderObject,
  ) => renderObject.surfaceKey = surfaceKey;
}

class _RenderSheetHitRegion extends RenderProxyBox {
  _RenderSheetHitRegion(this.surfaceKey);
  GlobalKey surfaceKey;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final surface = surfaceKey.currentContext?.findRenderObject();
    if (surface is! RenderBox || !surface.hasSize) return false;
    final local = surface.globalToLocal(localToGlobal(position));
    if (surface is RenderSheetAnimatedSize) {
      if (!surface.shape.getOuterPath(surface.surfaceRect).contains(local)) {
        return false;
      }
    } else if (!(Offset.zero & surface.size).contains(local)) {
      return false;
    }
    return super.hitTest(result, position: position);
  }
}
