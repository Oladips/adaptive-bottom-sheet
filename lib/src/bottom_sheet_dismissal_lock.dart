import 'package:flutter/widgets.dart';

import 'base_bottom_sheet_back_handler.dart';

/// Prevents user dismissal while the enclosing sheet page is active.
///
/// Multiple locks can coexist on a page. The host still controls loading
/// feedback, and the sheet controller can explicitly close with a result.
class BottomSheetDismissalLock extends StatefulWidget {
  const BottomSheetDismissalLock({
    super.key,
    required this.locked,
    required this.child,
  });

  final bool locked;
  final Widget child;

  @override
  State<BottomSheetDismissalLock> createState() =>
      _BottomSheetDismissalLockState();
}

class _BottomSheetDismissalLockState extends State<BottomSheetDismissalLock> {
  SheetPageScope? _scope;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = context.dependOnInheritedWidgetOfExactType<SheetPageScope>();
    if (scope?.entry != _scope?.entry) _setLock(false);
    _scope = scope;
    _setLock(widget.locked);
  }

  @override
  void didUpdateWidget(BottomSheetDismissalLock oldWidget) {
    super.didUpdateWidget(oldWidget);
    _setLock(widget.locked);
  }

  void _setLock(bool locked) {
    final scope = _scope;
    if (scope == null) return;
    final locks = scope.entry.dismissalLocks;
    final wasLocked = locks.isNotEmpty;
    if (locked) {
      locks.add(this);
    } else {
      locks.remove(this);
    }
    if (wasLocked != locks.isNotEmpty && scope.isActive) {
      // Descendants can add or remove a lock while the sheet is building.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scope.isActive) scope.controller.refreshBackPolicy();
      });
    }
  }

  @override
  void dispose() {
    _setLock(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
