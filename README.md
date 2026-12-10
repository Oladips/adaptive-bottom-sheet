# Adaptive Bottom Sheet

Adaptive bottom sheets for Flutter Material apps. The package provides a glass presentation on iOS and a standard sheet on Android and other Flutter targets. A sheet can contain multiple pages, preserve their state during navigation, and return typed results from individual pages and the sheet itself.

The package declares Flutter 3.50.0 and Dart 3.14.0 as its minimum versions. It uses `stupid_simple_sheet` for route presentation and `screen_corner_radius` for device radii. A built-in radius is used when the native plugin is unavailable.

## Install locally

Add the package to your app's `pubspec.yaml`. The path is relative to that app.

```yaml
dependencies:
  adaptive_bottom_sheet:
    path: ../adaptive_bottom_sheet
```

For a shared private repository, you can use a Git dependency with the package's repository-relative path and a pinned tag or commit.

## Open a sheet

Call `show` from a context under a Material app with a navigator. Set `useRootNavigator: true` to open it above a nested navigator.

```dart
import 'package:adaptive_bottom_sheet/adaptive_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';

Future<String?> pickFrequency(BuildContext context) {
  return BaseBottomSheetService.show<String>(
    context: context,
    builder: (sheetContext) {
      final sheet = BaseBottomSheetService.of<String>(sheetContext);
      return BaseBottomSheetPage(
        title: 'Summary frequency',
        child: ListTile(
          title: const Text('Weekly'),
          onTap: () => sheet.close('Weekly'),
        ),
      );
    },
  );
}
```

Use `sheet.push<R>(page)` and `sheet.pop<R>(result)` for a step that returns a value to the previous page. Use `sheet.close(result)` to complete the entire flow. For keyed navigation, pass `pageKey` to `show` for the root and a widget key for each pushed page. `removePage(key)` leaves the stack as it is when the key is absent.

`BaseBottomSheetPage` scrolls ordinary content when it exceeds the available height. Set `scrollable: true` for a child that provides its own scroll view. Use `expand: true` for a full-height layout such as a lazy list.

For applications that call `Navigator.push` directly, `BaseBottomSheetService.createRoute<T>` accepts the same presentation options and returns the adaptive route. Push it on the navigator selected by `useRootNavigator`.

## Match your design system

Set `ThemeData.bottomSheetTheme` on the host app. The sheet reads `modalBackgroundColor` (falling back to `backgroundColor`), `dragHandleColor`, and `modalBarrierColor`. The default header uses Material typography and localized control labels. Pass `headerBuilder` to `BaseBottomSheetPage` to render a custom header using the supplied title and nullable back and close callbacks.

Wrap content in `BottomSheetDismissalLock(locked: isSaving, child: content)` when an operation needs to keep the sheet open. A lock applies while its page is active and blocks system back, drag dismissal, outside taps, and the header's dismissal actions. The host app renders any progress feedback. The controller can still explicitly complete the sheet with `close(result)`.

## Try the example

Add the path dependency to a Flutter app, copy [example/example.dart](example/example.dart) into its `lib/main.dart`, then run that app on a device or simulator. The example opens a preferences sheet, pushes a frequency picker that returns a typed value, and locks dismissal during a simulated save.

Run the package checks from this directory.

```sh
flutter pub get
flutter analyze
flutter test
```

<!-- ## Prepare a release

Version `0.1.0` is configured for private use with `publish_to: "none"`. Before publishing, confirm the package name is available and that you have permission to release the extracted code. Add the approved `LICENSE` and repository metadata, update the version and changelog as needed, then remove `publish_to: "none"` and run `dart pub publish --dry-run` from this directory. -->
