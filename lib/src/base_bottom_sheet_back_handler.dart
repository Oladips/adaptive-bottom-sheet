import 'package:material_ui/material_ui.dart';

import 'base_bottom_sheet_controller.dart';

/// Associates retained feature content with its own sheet entry.
class SheetPageScope extends InheritedWidget {
  const SheetPageScope({
    super.key,
    required this.controller,
    required this.entry,
    required super.child,
  });

  final BaseBottomSheetController controller;
  final SheetEntry entry;

  static SheetPageScope? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SheetPageScope>();

  bool get isActive =>
      !controller.isClosed && !controller.closing && controller.active == entry;

  @override
  bool updateShouldNotify(SheetPageScope oldWidget) =>
      controller != oldWidget.controller || entry != oldWidget.entry;
}

/// Sheet-local equivalent of PopScope, preserving feature cleanup on back.
/// Outside a sheet it retains ordinary route-level PopScope behavior.
class BaseBottomSheetBackHandler<T> extends StatefulWidget {
  const BaseBottomSheetBackHandler({
    super.key,
    this.canPop = true,
    this.onPopInvokedWithResult,
    required this.child,
  });

  final bool canPop;
  final void Function(bool, T?)? onPopInvokedWithResult;
  final Widget child;

  @override
  State<BaseBottomSheetBackHandler<T>> createState() =>
      _BaseBottomSheetBackHandlerState<T>();
}

class _BaseBottomSheetBackHandlerState<T>
    extends State<BaseBottomSheetBackHandler<T>> {
  SheetPageScope? _scope;
  SheetEntry? _registeredEntry;
  bool? _registeredCanPop;
  bool? _registeredHasCallback;

  void _handle(bool didPop, dynamic result) {
    widget.onPopInvokedWithResult?.call(didPop, result as T?);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scope = SheetPageScope.maybeOf(context);
    _register();
  }

  @override
  void didUpdateWidget(BaseBottomSheetBackHandler<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _register();
  }

  void _register() {
    final scope = _scope;
    if (scope == null) return;
    final hasCallback = widget.onPopInvokedWithResult != null;
    if (_registeredEntry == scope.entry &&
        _registeredCanPop == widget.canPop &&
        _registeredHasCallback == hasCallback) {
      return;
    }
    _registeredEntry = scope.entry;
    _registeredCanPop = widget.canPop;
    _registeredHasCallback = hasCallback;
    if (widget.canPop) {
      scope.entry.backHandlers.remove(this);
    } else {
      scope.entry.backHandlers[this] = widget.onPopInvokedWithResult == null
          ? (_, _) {}
          : _handle;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) scope.controller.refreshBackPolicy();
    });
  }

  @override
  void dispose() {
    final scope = _scope;
    scope?.entry.backHandlers.remove(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scope != null && !scope.controller.isClosed) {
        scope.controller.refreshBackPolicy();
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _scope != null
      ? widget.child
      : PopScope<T>(
          canPop: widget.canPop,
          onPopInvokedWithResult: _handle,
          child: widget.child,
        );
}
