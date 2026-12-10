import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'base_bottom_sheet_page.dart';

/// A sheet-local stack. T is the result type of the entire sheet.
class BaseBottomSheetController<T> extends ChangeNotifier {
  BaseBottomSheetController({
    required WidgetBuilder builder,
    required this.dismissible,
    this.showDragHandle = true,
    Key? pageKey,
  }) : _entries = [
         SheetEntry<void>(Builder(builder: builder), pageKey: pageKey),
       ];

  final bool dismissible;
  final bool showDragHandle;
  final List<SheetEntry<dynamic>> _entries;
  final List<SheetEntry<dynamic>> _retired = [];
  bool _closed = false;
  bool closing = false;
  bool forward = true;
  SheetEntry<dynamic>? outgoing;
  late void Function(T? result) dismissRoute;

  bool get canPop => !_closed && _entries.length > 1;
  bool get isClosed => _closed;
  bool get isDismissalLocked => active.dismissalLocks.isNotEmpty;
  int get pageCount => _entries.length;
  int get pageIndex => _entries.length - 1;
  SheetEntry<dynamic> get active => _entries.last;
  List<SheetEntry<dynamic>> get visibleEntries => [..._entries, ..._retired];

  Future<R?> push<R>(Widget page) {
    if (_closed) throw StateError('The bottom sheet is closed.');
    finishTransition(notify: false);
    outgoing = active;
    forward = true;
    final entry = SheetEntry<R>(page, pageKey: page.key);
    _entries.add(entry);
    notifyListeners();
    return entry.result.future;
  }

  /// Builds a feature page once, retaining its state on subsequent back steps.
  void pushBuilder(Widget Function() builder) {
    final page = builder();
    if (page.key != null &&
        _entries.any((entry) => entry.pageKey == page.key)) {
      return;
    }
    push<dynamic>(
      page is BaseBottomSheetPage
          ? page
          : BaseBottomSheetPage(
              key: page.key,
              showClose: false,
              contentPadding: EdgeInsets.zero,
              child: page,
            ),
    );
  }

  /// Removes a named step, including an earlier step after a successful action.
  void removePage(Key key) {
    if (_closed || closing) return;
    final index = _entries.indexWhere((entry) => entry.pageKey == key);
    if (index < 0) return;
    if (_entries.length == 1) {
      close();
      return;
    }
    if (index == _entries.length - 1) {
      pop();
      return;
    }
    final removed = _entries.removeAt(index);
    removed.complete(null);
    notifyListeners();
  }

  void handleBack() {
    if (_closed || closing || isDismissalLocked) return;
    final handler = active.backHandler;
    if (handler != null) {
      handler(false, null);
    } else {
      pop();
    }
  }

  void refreshBackPolicy() {
    if (!_closed) notifyListeners();
  }

  /// Pops a local page, or requests dismissal at the root.
  /// R must match the result type supplied to push<R>.
  void pop<R>([R? result]) {
    if (_closed) return;
    if (!canPop) {
      requestDismiss();
      return;
    }
    // Complete before mutation so a wrong result type cannot corrupt the stack.
    active.complete(result);
    finishTransition(notify: false);
    outgoing = _entries.removeLast();
    _retired.add(outgoing!);
    forward = false;
    notifyListeners();
  }

  /// Explicit completion is allowed even when user dismissal is disabled.
  void close([T? result]) {
    if (_closed || closing) return;
    closing = true;
    dismissRoute(result);
  }

  void requestDismiss() {
    if (dismissible && !isDismissalLocked) close();
  }

  void finishTransition({bool notify = true}) {
    outgoing = null;
    _retired.clear();
    if (notify && !_closed) notifyListeners();
  }

  void didClose() {
    if (_closed) return;
    _closed = true;
    for (final entry in visibleEntries) {
      entry.complete(null);
    }
  }

  @override
  void dispose() {
    didClose();
    super.dispose();
  }
}

/// Internal entry: exactly one mounted subtree and one completion per push.
class SheetEntry<R> {
  SheetEntry(this.child, {this.pageKey});
  final Widget child;
  final Key? pageKey;
  final Map<Object, void Function(bool, dynamic)> backHandlers = {};
  void Function(bool, dynamic)? get backHandler =>
      backHandlers.isEmpty ? null : backHandlers.values.last;
  final Set<Object> dismissalLocks = {};
  final LocalKey key = UniqueKey();
  final Completer<R?> result = Completer<R?>();

  void complete(Object? value) {
    if (!result.isCompleted) result.complete(value as R?);
  }
}

class BaseBottomSheetScope
    extends InheritedNotifier<BaseBottomSheetController> {
  const BaseBottomSheetScope({
    super.key,
    required BaseBottomSheetController controller,
    required super.child,
  }) : super(notifier: controller);

  static BaseBottomSheetController<T>? maybeOf<T>(BuildContext context) =>
      context
              .dependOnInheritedWidgetOfExactType<BaseBottomSheetScope>()
              ?.notifier
          as BaseBottomSheetController<T>?;

  static BaseBottomSheetController<T> of<T>(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<BaseBottomSheetScope>();
    if (scope == null) {
      throw FlutterError('Use a context inside BaseBottomSheetService.show.');
    }
    return scope.notifier! as BaseBottomSheetController<T>;
  }
}
