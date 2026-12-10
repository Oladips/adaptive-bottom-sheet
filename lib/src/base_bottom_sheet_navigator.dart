import 'package:material_ui/material_ui.dart';

import 'sheet_motion.dart';
import 'base_bottom_sheet_controller.dart';
import 'base_bottom_sheet_back_handler.dart';
import 'base_bottom_sheet_style.dart';

/// Only the active, non-positioned child contributes to Stack's natural size.
/// Retained pages are single trees, never measurement copies.
class BaseBottomSheetNavigator extends StatefulWidget {
  const BaseBottomSheetNavigator({super.key, required this.controller});
  final BaseBottomSheetController controller;

  @override
  State<BaseBottomSheetNavigator> createState() => _SheetNavigatorState();
}

class _SheetNavigatorState extends State<BaseBottomSheetNavigator>
    with TickerProviderStateMixin {
  late final AnimationController _transition;
  late final Animation<double> _progress;

  @override
  void initState() {
    super.initState();
    _transition = AnimationController(vsync: this, value: 1)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          widget.controller.finishTransition();
        }
      });
    _progress = _transition.drive(CurveTween(curve: SheetMotion.standardCurve));
    widget.controller.addListener(_changed);
  }

  void _changed() {
    if (widget.controller.outgoing == null) return;
    FocusScope.of(context).unfocus();
    _transition.duration = SheetMotion.resolve(context, SheetMotion.standard);
    _transition.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _transition.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return LayoutBuilder(
      builder: (context, constraints) => Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.hardEdge,
        children: [
          for (final entry in controller.visibleEntries)
            Positioned(
              key: entry.key,
              top: entry == controller.active ? null : 0,
              left: entry == controller.active ? null : 0,
              right: entry == controller.active ? null : 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: constraints.maxWidth,
                  maxWidth: constraints.maxWidth,
                  maxHeight: constraints.maxHeight,
                ),
                child: TickerMode(
                  enabled: entry == controller.active,
                  child: ExcludeFocus(
                    excluding: entry != controller.active,
                    child: IgnorePointer(
                      ignoring: entry != controller.active,
                      child: ExcludeSemantics(
                        excluding: entry != controller.active,
                        child: Offstage(
                          offstage:
                              entry != controller.active &&
                              entry != controller.outgoing,
                          child: AnimatedBuilder(
                            animation: _progress,
                            child: SheetPageScope(
                              controller: controller,
                              entry: entry,
                              child: entry.child,
                            ),
                            builder: (context, child) {
                              final incoming = entry == controller.active;
                              final t = _progress.value;
                              final direction = controller.forward ? 1 : -1;
                              final distance = BaseBottomSheetStyle.pageTravel;
                              return Transform.translate(
                                offset: Offset(
                                  direction *
                                      distance *
                                      (incoming ? 1 - t : -t),
                                  0,
                                ),
                                child: Opacity(
                                  opacity: incoming ? t : 1 - t,
                                  child: child,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
