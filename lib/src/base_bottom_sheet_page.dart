import 'package:material_ui/material_ui.dart';

import 'base_bottom_sheet_controller.dart';
import 'base_bottom_sheet_style.dart';
import 'sheet_animated_size.dart';

/// Builds a sheet header. Null actions are unavailable for the current page.
typedef BottomSheetHeaderBuilder = Widget Function(
  BuildContext context, {
  required String? title,
  required VoidCallback? onBack,
  required VoidCallback? onClose,
});

/// Ordinary content scrolls automatically above the maximum available height.
/// Set [scrollable] when child already contains a ScrollView: it then receives
/// bounded constraints directly. Use shrinkWrap for a content-sized ListView;
/// use expand for a large lazy list, grid, or a page-like form.
/// Do not override ScrollConfiguration or physics inside a sheet.
class BaseBottomSheetPage extends StatelessWidget {
  const BaseBottomSheetPage({
    super.key,
    required this.child,
    this.title,
    this.headerBuilder,
    this.expand = false,
    this.scrollable = false,
    this.showHandle = true,
    this.showBack = false,
    this.showClose = true,
    this.contentPadding = BaseBottomSheetStyle.padding,
  });

  final Widget child;
  final String? title;
  final BottomSheetHeaderBuilder? headerBuilder;
  final bool expand;
  final bool scrollable;
  final bool showHandle;
  final bool showBack;
  final bool showClose;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final controller = BaseBottomSheetScope.of<dynamic>(context);
    final drag = SheetDragScope.maybeOf(context);
    final back = showBack && controller.canPop;
    final close = showClose && controller.dismissible;
    final onBack = back && !controller.isDismissalLocked
        ? controller.handleBack
        : null;
    final onClose = close && !controller.isDismissalLocked
        ? controller.requestDismiss
        : null;
    final content = Padding(
      padding: contentPadding,
      child: scrollable ? child : SingleChildScrollView(child: child),
    );

    return Column(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHandle && controller.showDragHandle)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: drag?.enabled == true
                ? (_) => drag?.surface?.beginDrag()
                : null,
            onVerticalDragUpdate: drag?.enabled == true
                ? (details) => drag?.surface?.dragBy(details.primaryDelta ?? 0)
                : null,
            onVerticalDragEnd: drag?.enabled == true
                ? (details) => drag?.surface?.endDrag(
                    details.velocity.pixelsPerSecond.dy,
                  )
                : null,
            onVerticalDragCancel: drag?.enabled == true
                ? () => drag?.surface?.endDrag(0)
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: Container(
                  width: BaseBottomSheetStyle.handleSize.width,
                  height: BaseBottomSheetStyle.handleSize.height,
                  decoration: BoxDecoration(
                    color: BaseBottomSheetStyle.handle(context),
                    borderRadius: BaseBottomSheetStyle.handleRadius,
                  ),
                ),
              ),
            ),
          ),
        if (headerBuilder != null || title != null || back || close)
          Padding(
            padding: BaseBottomSheetStyle.padding,
            child: (headerBuilder ?? _buildDefaultHeader)(
              context,
              title: title,
              onBack: onBack,
              onClose: onClose,
            ),
          ),
        Flexible(
          fit: expand ? .tight : .loose,
          child: content,
        ),
      ],
    );
  }
}

Widget _buildDefaultHeader(
  BuildContext context, {
  required String? title,
  required VoidCallback? onBack,
  required VoidCallback? onClose,
}) {
  final labels = MaterialLocalizations.of(context);
  return SizedBox(
    height: kMinInteractiveDimension,
    child: Row(
      children: [
        SizedBox.square(
          dimension: kMinInteractiveDimension,
          child: onBack == null
              ? null
              : IconButton(
                  tooltip: labels.backButtonTooltip,
                  onPressed: onBack,
                  icon: const BackButtonIcon(),
                ),
        ),
        Expanded(
          child: Text(
            title ?? '',
            style: Theme.of(context).textTheme.titleMedium,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox.square(
          dimension: kMinInteractiveDimension,
          child: onClose == null
              ? null
              : IconButton(
                  tooltip: labels.closeButtonTooltip,
                  onPressed: onClose,
                  icon: const Icon(Icons.close),
                ),
        ),
      ],
    ),
  );
}
