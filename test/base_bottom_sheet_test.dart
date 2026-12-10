import 'package:adaptive_bottom_sheet/adaptive_bottom_sheet.dart';
import 'package:adaptive_bottom_sheet/src/sheet_animated_size.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stupid_simple_sheet/stupid_simple_sheet.dart';

class _Harness {
  _Harness({required this.platform});
  final TargetPlatform platform;
  late ModalRoute<dynamic> route;
  late BaseBottomSheetController<String> sheet;
  late Future<String?> result;

  Future<void> open(
    WidgetTester tester, {
    bool dismissible = true,
    bool enableDrag = true,
    bool dismissOnBarrierTap = true,
    bool showDragHandle = true,
    bool useSafeArea = true,
    Widget? page,
    TargetPlatform? platform,
    bool reduceMotion = false,
    Key? pageKey,
    BottomSheetThemeData? sheetTheme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          platform: platform ?? this.platform,
          bottomSheetTheme: sheetTheme,
        ),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                result = BaseBottomSheetService.show<String>(
                  context: context,
                  dismissible: dismissible,
                  enableDrag: enableDrag,
                  dismissOnBarrierTap: dismissOnBarrierTap,
                  showDragHandle: showDragHandle,
                  useSafeArea: useSafeArea,
                  pageKey: pageKey,
                  builder: (context) {
                    route = ModalRoute.of(context)!;
                    sheet = BaseBottomSheetService.of<String>(context);
                    return page ?? _page('A', 100);
                  },
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }
}

Widget _page(String name, double height) => BaseBottomSheetPage(
  title: name,
  showBack: true,
  child: SizedBox(height: height, child: Text('Content $name')),
);

RenderSheetAnimatedSize _surface(WidgetTester tester) => tester
    .renderObject<RenderSheetAnimatedSize>(find.byType(SheetAnimatedSize));

Rect _surfaceRect(WidgetTester tester) {
  final surface = _surface(tester);
  return surface.surfaceRect.shift(surface.localToGlobal(Offset.zero));
}

double _height(WidgetTester tester) => _surfaceRect(tester).height;

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group(platform.name, () => _platformTests(platform));
  }
}

void _platformTests(TargetPlatform platform) {
  void platformTest(String description, WidgetTesterCallback callback) {
    testWidgets(
      description,
      callback,
      variant: TargetPlatformVariant({platform}),
    );
  }

  final isIOS = platform == TargetPlatform.iOS;
  const bottomGap = 8.0;

  const radiusChannel = MethodChannel('screen_corner_radius');
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(radiusChannel, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(radiusChannel, null);
  });

  Finder visibleSurface() => find.byType(SheetAnimatedSize);

  platformTest('sheet content does not apply the status bar inset again', (
    tester,
  ) async {
    const marker = ValueKey('first-sheet-row');
    final h = _Harness(platform: platform);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    Future<void> openContent({required bool safeArea}) => h.open(
      tester,
      page: BaseBottomSheetPage(
        showClose: false,
        scrollable: true,
        child: safeArea
            ? const SafeArea(child: SizedBox(key: marker, height: 100))
            : SizedBox(
                height: 100,
                child: ListView(
                  children: const [SizedBox(key: marker, height: 24)],
                ),
              ),
      ),
    );

    for (final safeArea in [true, false]) {
      tester.view.padding = FakeViewPadding.zero;
      tester.view.viewPadding = FakeViewPadding.zero;
      await openContent(safeArea: safeArea);
      final baseline =
          tester.getTopLeft(find.byKey(marker)).dy - _surfaceRect(tester).top;
      h.sheet.close();
      await tester.pumpAndSettle();

      for (final top in [24.0, 48.0]) {
        tester.view.padding = FakeViewPadding(
          top: top * tester.view.devicePixelRatio,
        );
        tester.view.viewPadding = FakeViewPadding(
          top: top * tester.view.devicePixelRatio,
        );
        await openContent(safeArea: safeArea);
        expect(
          tester.getTopLeft(find.byKey(marker)).dy - _surfaceRect(tester).top,
          closeTo(baseline, 0.01),
          reason: 'top inset $top, SafeArea: $safeArea',
        );
        h.sheet.close();
        await tester.pumpAndSettle();
      }
    }
    expect(tester.takeException(), isNull);
  });

  platformTest(
    'height, margins and corners morph together in both directions',
    (tester) async {
      final h = _Harness(platform: platform);
      await h.open(tester);
      final compact = _surfaceRect(tester);
      h.sheet.push<void>(_page('Expanded', 1200));
      await tester.pump();
      var previous = compact;
      var intermediateMargins = 0;
      for (var frame = 0; frame < 45; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final rect = _surfaceRect(tester);
        expect(rect.height, greaterThanOrEqualTo(previous.height - 0.1));
        expect(rect.left, lessThanOrEqualTo(previous.left + 0.01));
        expect(rect.left, inInclusiveRange(0, 8));
        if (rect.left > 0.01 && rect.left < 7.99) intermediateMargins++;
        previous = rect;
      }
      await tester.pumpAndSettle();
      expect(intermediateMargins, greaterThan(2));
      expect(_surfaceRect(tester).left, closeTo(0, 0.01));
      expect(_surfaceRect(tester).bottom, closeTo(600, 0.01));
      final shape = _surface(tester).shape;
      final radius = switch (shape) {
        RoundedSuperellipseBorder(:final borderRadius) => borderRadius,
        RoundedRectangleBorder(:final borderRadius) => borderRadius,
        _ => throw StateError('Unexpected shape'),
      }.resolve(TextDirection.ltr);
      expect(radius.bottomLeft.x, closeTo(0, 0.01));
      h.sheet.pop();
      await tester.pump();
      previous = _surfaceRect(tester);
      for (var frame = 0; frame < 45; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final rect = _surfaceRect(tester);
        expect(rect.height, lessThanOrEqualTo(previous.height + 0.1));
        expect(rect.left, greaterThanOrEqualTo(previous.left - 0.01));
        previous = rect;
      }
      await tester.pumpAndSettle();
      expect(_surfaceRect(tester).left, closeTo(compact.left, 0.01));
      expect(_surfaceRect(tester).height, closeTo(compact.height, 0.01));
      expect(tester.takeException(), isNull);
    },
  );

  platformTest('handle tracks the finger and snaps between compact and full', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    final compact = _surfaceRect(tester);
    final gesture = await tester.startGesture(
      Offset(compact.center.dx, compact.top + 15),
    );
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    for (var step = 0; step < 12; step++) {
      await gesture.moveBy(const Offset(0, -25));
      await tester.pump(const Duration(milliseconds: 30));
    }
    final during = _surfaceRect(tester);
    expect(during.height, greaterThan(compact.height + 200));
    expect(during.left, lessThan(compact.left));
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    final full = _surfaceRect(tester);
    expect(full.left, closeTo(0, 0.01));
    expect(full.bottom, closeTo(600, 0.01));
    expect(h.sheet.isClosed, isFalse);
    final down = await tester.startGesture(
      Offset(full.center.dx, full.top + 15),
    );
    await down.moveBy(const Offset(0, 30));
    await tester.pump();
    for (var step = 0; step < 12; step++) {
      await down.moveBy(const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await down.up();
    await tester.pumpAndSettle();
    expect(h.sheet.isClosed, isFalse);
    expect(_surfaceRect(tester).left, closeTo(8, 0.01));
    expect(_height(tester), closeTo(compact.height, 0.01));
    expect(tester.takeException(), isNull);
  });

  platformTest(
    'keyboard spacing follows every inset frame and restores compact',
    (tester) async {
      final h = _Harness(platform: platform);
      var mounts = 0;
      await h.open(
        tester,
        page: BaseBottomSheetPage(
          child: _MountCounter(onMount: () => mounts++),
        ),
      );
      final compact = _surfaceRect(tester);
      await tester.tap(find.byType(TextField));
      addTearDown(tester.view.resetViewInsets);
      for (final inset in [10.0, 30.0, 60.0, 100.0, 150.0, 200.0, 250.0]) {
        tester.view.viewInsets = FakeViewPadding(
          bottom: inset * tester.view.devicePixelRatio,
        );
        await tester.pump(const Duration(milliseconds: 16));
        final rect = _surfaceRect(tester);
        expect(rect.left, closeTo(compact.left, 0.01));
        expect(rect.height, closeTo(compact.height, 0.01));
        expect(rect.bottom, lessThanOrEqualTo(600 - inset + 0.01));
      }
      expect(_surfaceRect(tester).left, closeTo(compact.left, 0.01));
      for (final inset in [200.0, 150.0, 100.0, 60.0, 30.0, 10.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(
          bottom: inset * tester.view.devicePixelRatio,
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(_surfaceRect(tester).top, lessThanOrEqualTo(compact.top + 1));
      }
      await tester.pumpAndSettle();
      expect(_surfaceRect(tester).left, closeTo(compact.left, 0.01));
      expect(_height(tester), closeTo(compact.height, 0.01));
      expect(mounts, 1);
      expect(tester.takeException(), isNull);
    },
  );

  platformTest('options menu leaves the sheet stationary', (tester) async {
    final h = _Harness(platform: platform);
    var selected = false;
    await h.open(
      tester,
      page: BaseBottomSheetPage(
        child: PopupMenuButton<bool>(
          tooltip: 'Options',
          onSelected: (value) => selected = value,
          itemBuilder: (_) => const [
            PopupMenuItem(value: true, child: Text('Delete beneficiary')),
          ],
        ),
      ),
    );
    final surface = tester.element(visibleSurface());
    final initialTransform = surface.renderObject!.getTransformTo(null);

    void expectStationary() {
      expect(surface.renderObject!.getTransformTo(null), initialTransform);
      if (isIOS) expect(h.route.secondaryAnimation!.value, 0);
    }

    await tester.tap(find.byTooltip('Options'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expectStationary();
    await tester.pumpAndSettle();
    expect(find.text('Delete beneficiary'), findsOneWidget);
    expectStationary();

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Delete beneficiary'), findsNothing);
    expect(h.route.isCurrent, isTrue);
    expectStationary();

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete beneficiary'));
    await tester.pumpAndSettle();
    expect(selected, isTrue);
    expect(h.route.isCurrent, isTrue);
    expectStationary();
  });

  if (isIOS) {
    platformTest('another sheet still scales the underlying glass sheet', (
      tester,
    ) async {
      final h = _Harness(platform: platform);
      await h.open(tester);
      final surface = tester.element(visibleSurface());
      final initialTransform = surface.renderObject!.getTransformTo(null);
      final result = BaseBottomSheetService.show<void>(
        context: surface,
        builder: (_) => _page('Second sheet', 150),
      );
      await tester.pumpAndSettle();
      expect(h.route.secondaryAnimation!.value, 1);
      expect(
        surface.renderObject!.getTransformTo(null),
        isNot(initialTransform),
      );

      Navigator.of(surface).pop();
      await tester.pumpAndSettle();
      await result;
      expect(h.route.secondaryAnimation!.value, 0);
      expect(surface.renderObject!.getTransformTo(null), initialTransform);
    });
  }

  platformTest('floating margins and device bottom radii match the inset', (
    tester,
  ) async {
    var calls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      radiusChannel,
      (_) async {
        calls++;
        return <String, double>{
          'topLeft': 60,
          'topRight': 60,
          'bottomLeft': 60,
          'bottomRight': 52,
        };
      },
    );
    final h = _Harness(platform: platform);
    await h.open(tester);
    final rect = _surfaceRect(tester);
    expect(rect.left, 8);
    expect(rect.right, 800 - 8);
    expect(rect.bottom, 600 - bottomGap);
    final surface = _surface(tester);
    final radius = switch (surface.shape) {
      RoundedSuperellipseBorder(:final borderRadius) => borderRadius,
      RoundedRectangleBorder(:final borderRadius) => borderRadius,
      _ => throw StateError('Unexpected surface shape'),
    }.resolve(TextDirection.ltr);
    expect(radius.topLeft.x, 36);
    expect(radius.topRight.x, 36);
    expect(radius.bottomLeft.x, 52);
    expect(radius.bottomRight.x, 44);
    h.sheet.push<void>(_page('Next', 150));
    await tester.pumpAndSettle();
    expect(calls, 1); // No platform calls during page/height animations.
    tester.view.physicalSize = Size(
      600 * tester.view.devicePixelRatio,
      400 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  platformTest('platform bottom spacing respects safe insets and keyboard', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetViewInsets);
    await h.open(tester);
    final initialHeight = _height(tester);
    // Android clears navigation; iOS adds no internal safe-area padding.
    for (final inset in [24.0, 48.0]) {
      tester.view.viewPadding = FakeViewPadding(
        bottom: inset * tester.view.devicePixelRatio,
      );
      tester.view.padding = FakeViewPadding(
        bottom: inset * tester.view.devicePixelRatio,
      );
      await tester.pumpAndSettle();
      expect(
        _surfaceRect(tester).bottom,
        isIOS ? 600 - bottomGap : 600 - inset - bottomGap,
      );
      expect(
        _height(tester),
        closeTo(initialHeight, 0.01),
      );
      expect(
        _surfaceRect(tester).bottom,
        isIOS ? 600 - bottomGap : 600 - inset - bottomGap,
      );
    }
    tester.view.padding = FakeViewPadding.zero;
    tester.view.viewInsets = FakeViewPadding(
      bottom: 250 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();
    expect(_surfaceRect(tester).bottom, 600 - 250 - bottomGap);
    expect(_height(tester), closeTo(initialHeight, 0.01));
    tester.view.resetViewInsets();
    tester.view.padding = FakeViewPadding(
      bottom: 48 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();
    expect(
      _surfaceRect(tester).bottom,
      isIOS ? 600 - bottomGap : 600 - 48 - bottomGap,
    );
    h.sheet.close();
    await tester.pumpAndSettle();
    await h.open(tester, useSafeArea: false);
    expect(_surfaceRect(tester).bottom, 600 - bottomGap);
    expect(tester.takeException(), isNull);
  });

  platformTest('unavailable corner plugin uses rounded fallback', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      radiusChannel,
      (_) async => throw PlatformException(code: 'unavailable'),
    );
    final h = _Harness(platform: platform);
    await h.open(tester);
    final surface = _surface(tester);
    final radius = switch (surface.shape) {
      RoundedSuperellipseBorder(:final borderRadius) => borderRadius,
      RoundedRectangleBorder(:final borderRadius) => borderRadius,
      _ => throw StateError('Unexpected surface shape'),
    }.resolve(TextDirection.ltr);
    expect(radius.bottomLeft.x, 24);
    expect(radius.bottomRight.x, 24);
    expect(tester.takeException(), isNull);
  });

  platformTest('side and bottom gaps remain tappable for dismissal', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    for (final edge in ['left', 'right', 'bottom']) {
      await h.open(tester);
      final rect = _surfaceRect(tester);
      final point = switch (edge) {
        'left' => Offset(rect.left - 4, rect.center.dy),
        'right' => Offset(rect.right + 4, rect.center.dy),
        _ => Offset(rect.center.dx, rect.bottom + 4),
      };
      await tester.tapAt(point);
      await tester.pumpAndSettle();
      expect(h.sheet.isClosed, isTrue, reason: edge);
    }
  });

  platformTest('tap just above visible sheet dismisses the whole flow', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    h.sheet.push<void>(_page('Nested', 100));
    await tester.pumpAndSettle();
    final rect = _surfaceRect(tester);
    await tester.tapAt(Offset(rect.center.dx, rect.top - 10));
    await tester.pumpAndSettle();
    expect(h.sheet.isClosed, isTrue);
    expect(await h.result, isNull);
  });

  platformTest('slow drag uses compact sheet height to dismiss', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    final rect = _surfaceRect(tester);
    final gesture = await tester.startGesture(
      Offset(rect.center.dx, rect.top + 15),
    );
    for (var step = 0; step < 12; step++) {
      await gesture.moveBy(Offset(0, rect.height * 0.75 / 12));
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(h.sheet.isClosed, isTrue);
    expect(await h.result, isNull);
  });

  platformTest('outside tap setting is independent from drag dismissal', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester, dismissOnBarrierTap: false);
    final rect = _surfaceRect(tester);
    await tester.tapAt(Offset(rect.center.dx, rect.top - 10));
    await tester.pumpAndSettle();
    expect(h.sheet.isClosed, isFalse);
    await tester.fling(find.text('A'), const Offset(0, 450), 1600);
    await tester.pumpAndSettle();
    expect(h.sheet.isClosed, isTrue);
  });

  platformTest('one handle sits inside surface and can be hidden', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    Finder handle() => find.byWidgetPredicate(
      (widget) =>
          widget is Container &&
          widget.constraints?.maxWidth == 60 &&
          widget.constraints?.maxHeight == 5,
    );
    await h.open(tester);
    expect(handle(), findsOneWidget);
    final rect = _surfaceRect(tester);
    expect(tester.getRect(handle()).top, closeTo(rect.top + 12, 1));
    h.sheet.close();
    await tester.pumpAndSettle();
    await h.open(tester, showDragHandle: false);
    expect(handle(), findsNothing);
  });

  platformTest('selects the expected platform route', (tester) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    if (platform == TargetPlatform.iOS) {
      expect(h.route, isA<StupidSimpleGlassSheetRoute<String>>());
      expect(find.byType(BackdropFilter), findsOneWidget);
    } else {
      expect(h.route, isA<StupidSimpleSheetRoute<String>>());
      expect(find.byType(BackdropFilter), findsNothing);
    }
  });
  platformTest('opens, renders, pushes, pops, canPop and typed page result', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    expect(find.text('Content A'), findsOneWidget);
    expect(h.sheet.canPop, isFalse);
    final pageResult = h.sheet.push<int>(_page('B', 350));
    await tester.pumpAndSettle();
    expect(find.text('Content A'), findsNothing);
    expect(find.text('Content B'), findsOneWidget);
    expect(h.sheet.canPop, isTrue);
    h.sheet.pop<int>(42);
    await tester.pumpAndSettle();
    expect(await pageResult, 42);
    expect(find.text('Content A'), findsOneWidget);
    expect(h.sheet.canPop, isFalse);
  });

  platformTest('system back pops local pages before dismissing the root', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    h.sheet.push<void>(_page('B', 350));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Content A'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Content A'), findsNothing);
    expect(await h.result, isNull);
  });

  platformTest('close resolves sheet and pending page futures exactly once', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    final page = h.sheet.push<int>(_page('B', 350));
    await tester.pumpAndSettle();
    h.sheet.close('selected bank');
    h.sheet.close('ignored');
    await tester.pumpAndSettle();
    expect(await h.result, 'selected bank');
    expect(await page, isNull);
    expect(h.sheet.isClosed, isTrue);
  });

  platformTest(
    'active height grows and shrinks, including during transitions',
    (
      tester,
    ) async {
      final h = _Harness(platform: platform);
      await h.open(tester);
      final a = _height(tester);
      expect(_height(tester), closeTo(a, 1));
      expect(_surfaceRect(tester).bottom, closeTo(600 - bottomGap, 1));
      h.sheet.push<void>(_page('B', 350));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(_height(tester), greaterThan(a));
      await tester.pumpAndSettle();
      final b = _height(tester);
      expect(b, greaterThan(a + 200));
      h.sheet.push<void>(_page('C', 60));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 70));
      expect(_height(tester), lessThan(b));
      await tester.pumpAndSettle();
      expect(_height(tester), lessThan(a));
      expect(_height(tester), closeTo(_height(tester), 1));
      expect(_surfaceRect(tester).bottom, closeTo(600 - bottomGap, 1));
      h.sheet.pop();
      await tester.pumpAndSettle();
      expect(_height(tester), closeTo(b, 0.01));
      h.sheet.pop();
      await tester.pumpAndSettle();
      expect(_height(tester), closeTo(a, 0.01));
    },
  );

  platformTest(
    'text and scroll state survive push/pop without duplicate mounts',
    (
      tester,
    ) async {
      final h = _Harness(platform: platform);
      var mounts = 0;
      await h.open(
        tester,
        page: _StatePage(onMount: () => mounts++),
      );
      await tester.enterText(find.byType(TextField), 'saved query');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -200),
      );
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(SingleChildScrollView),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      final offset = position.pixels;
      expect(offset, greaterThan(0));
      h.sheet.push<void>(_page('B', 60));
      await tester.pumpAndSettle();
      h.sheet.pop();
      await tester.pumpAndSettle();
      expect(mounts, 1);
      expect(find.text('saved query'), findsOneWidget);
      expect(position.pixels, closeTo(offset, 0.01));
      expect(tester.takeException(), isNull);
    },
  );

  platformTest(
    'locked sheet rejects barrier, drag, back but permits completion',
    (
      tester,
    ) async {
      final h = _Harness(platform: platform);
      await h.open(tester, dismissible: false);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.fling(find.text('A'), const Offset(0, 450), 1600);
      await tester.pumpAndSettle();
      expect(find.text('Content A'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsNothing);
      h.sheet.push<void>(_page('B', 200));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Content A'), findsOneWidget);
      h.sheet.close('done');
      await tester.pumpAndSettle();
      expect(await h.result, 'done');
    },
  );

  platformTest('barrier closes the whole flow and drag can be disabled', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester, enableDrag: false);
    await tester.fling(find.text('A'), const Offset(0, 450), 1600);
    await tester.pumpAndSettle();
    expect(find.text('Content A'), findsOneWidget);
    h.sheet.push<void>(_page('B', 200));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(await h.result, isNull);
    expect(find.text('Content B'), findsNothing);
  });

  platformTest('drag dismisses when enabled', (tester) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    await tester.fling(find.text('A'), const Offset(0, 450), 1600);
    await tester.pumpAndSettle();
    expect(await h.result, isNull);
    expect(find.text('Content A'), findsNothing);
  });

  platformTest('dismissal stays locked until the last lock releases', (
    tester,
  ) async {
    final firstLock = ValueNotifier(true);
    final secondLock = ValueNotifier(true);
    addTearDown(firstLock.dispose);
    addTearDown(secondLock.dispose);
    final h = _Harness(platform: platform);
    await h.open(
      tester,
      page: BaseBottomSheetPage(
        title: 'Saving',
        child: Column(
          children: [
            for (final lock in [firstLock, secondLock])
              ValueListenableBuilder<bool>(
                valueListenable: lock,
                builder: (_, locked, _) => BottomSheetDismissalLock(
                  locked: locked,
                  child: const SizedBox(height: 50),
                ),
              ),
          ],
        ),
      ),
    );
    final restingTop = _surfaceRect(tester).top;
    expect(find.byIcon(Icons.close), findsNothing);
    firstLock.value = false;
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(20, 20));
    await tester.binding.handlePopRoute();
    await tester.fling(find.text('Saving'), const Offset(0, 450), 1600);
    await tester.pumpAndSettle();
    expect(_surfaceRect(tester).top, closeTo(restingTop, 0.5));
    expect(h.route.isCurrent, isTrue);

    secondLock.value = false;
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(await h.result, isNull);
  });

  platformTest('locks follow the active page and permit explicit completion', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(
      tester,
      page: const BaseBottomSheetPage(
        title: 'Locked root',
        child: BottomSheetDismissalLock(
          locked: true,
          child: SizedBox(height: 80),
        ),
      ),
    );
    expect(find.byIcon(Icons.close), findsNothing);
    final pageResult = h.sheet.push<String>(_page('Details', 150));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await pageResult, isNull);
    expect(find.text('Locked root'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(h.route.isCurrent, isTrue);
    h.sheet.close('completed');
    await tester.pumpAndSettle();
    expect(await h.result, 'completed');
  });

  platformTest('keyed removal closes the root only for a matching key', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    const rootKey = ValueKey('root');
    await h.open(tester, pageKey: rootKey);
    h.sheet.removePage(const ValueKey('missing'));
    await tester.pumpAndSettle();
    expect(h.route.isCurrent, isTrue);
    h.sheet.removePage(rootKey);
    await tester.pumpAndSettle();
    expect(await h.result, isNull);
  });

  platformTest('uses Material sheet colors and accepts a custom header', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(
      tester,
      sheetTheme: const BottomSheetThemeData(
        modalBackgroundColor: Colors.orange,
        dragHandleColor: Colors.blue,
        modalBarrierColor: Colors.black26,
      ),
      page: BaseBottomSheetPage(
        title: 'Filters',
        headerBuilder: (
          context, {
          required title,
          required onBack,
          required onClose,
        }) => TextButton(onPressed: onClose, child: Text('Close $title')),
        child: const SizedBox(height: 100),
      ),
    );
    expect(
      tester.widget<SheetAnimatedSize>(visibleSurface()).color,
      Colors.orange,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Container &&
            widget.decoration is BoxDecoration &&
            (widget.decoration! as BoxDecoration).color == Colors.blue,
      ),
      findsOneWidget,
    );
    expect(h.route.barrierColor, Colors.black26);
    await tester.tap(find.text('Close Filters'));
    await tester.pumpAndSettle();
    expect(await h.result, isNull);
  });

  platformTest(
    'tall content is capped and scrollable, expanded lazy list works',
    (
      tester,
    ) async {
      final h = _Harness(platform: platform);
      await h.open(tester, page: _page('Tall', 1400));
      final cap = _height(tester);
      // Safe-area/route gaps and the floating bottom margin bound tall pages.
      expect(_height(tester), lessThan(600));
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        greaterThan(0),
      );
      h.sheet.push<void>(
        BaseBottomSheetPage(
          title: 'Expanded',
          expand: true,
          scrollable: true,
          child: ListView.builder(
            itemCount: 100,
            itemBuilder: (_, i) => ListTile(title: Text('Row $i')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_height(tester), closeTo(cap, 1));
      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(find.text('Row 0'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  platformTest('keyboard reduces available height once and restores it', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester, page: _StatePage(onMount: () {}));
    final before = _height(tester);
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = FakeViewPadding(
      bottom: 250 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(_height(tester), lessThan(before));
    final fieldContext = tester.element(find.byType(TextField));
    expect(MediaQuery.viewInsetsOf(fieldContext).bottom, 0);
    final sheetRect = _surfaceRect(tester);
    expect(sheetRect.bottom, closeTo(600 - 250, 1));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(_height(tester), closeTo(before, 1));
    expect(tester.takeException(), isNull);
  });

  platformTest(
    'keyboard dismissal never dips the sheet below its resting top',
    (
      tester,
    ) async {
      final h = _Harness(platform: platform);
      var mounts = 0;
      await h.open(tester, page: _StatePage(onMount: () => mounts++));
      final restingTop = tester.getTopLeft(find.byType(SheetAnimatedSize)).dy;
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = FakeViewPadding(
        bottom: 250 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      for (final inset in [240.0, 210.0, 160.0, 100.0, 40.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(
          bottom: inset * tester.view.devicePixelRatio,
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          tester.getTopLeft(find.byType(SheetAnimatedSize)).dy,
          lessThanOrEqualTo(restingTop + 1),
          reason: 'keyboard inset $inset',
        );
      }
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(SheetAnimatedSize)).dy,
        closeTo(restingTop, 1),
      );
      expect(h.route.isCurrent, isTrue);
      expect(mounts, 1);
      expect(tester.takeException(), isNull);
    },
  );

  platformTest('rapid pushes and pops leave correct page and height', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    final before = _height(tester);
    h.sheet.push<void>(_page('B', 350));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    h.sheet.push<void>(_page('C', 60));
    await tester.pump();
    h.sheet.pop();
    await tester.pump();
    h.sheet.pop();
    await tester.pumpAndSettle();
    expect(find.text('Content A'), findsOneWidget);
    expect(_height(tester), closeTo(before, 1));
    expect(tester.takeException(), isNull);
  });

  platformTest('header back restores the page; close completes the flow', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    h.sheet.push<void>(_page('B', 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButtonIcon));
    await tester.pumpAndSettle();
    expect(find.text('Content A'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(await h.result, isNull);
  });

  platformTest('reduced motion supports consecutive pushes and pops', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester, reduceMotion: true);
    h.sheet.push<void>(_page('B', 300));
    await tester.pumpAndSettle();
    expect(find.text('Content B'), findsOneWidget);
    h.sheet.pop();
    await tester.pumpAndSettle();
    expect(find.text('Content A'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  platformTest(
    'live active content changes resize without another navigation',
    (
      tester,
    ) async {
      final height = ValueNotifier<double>(80);
      addTearDown(height.dispose);
      final h = _Harness(platform: platform);
      await h.open(
        tester,
        page: BaseBottomSheetPage(
          title: 'Live content',
          child: ValueListenableBuilder<double>(
            valueListenable: height,
            builder: (_, value, _) => SizedBox(height: value),
          ),
        ),
      );
      final initial = _height(tester);
      height.value = 240;
      await tester.pumpAndSettle();
      expect(_height(tester), closeTo(initial + 160, 1));
      height.value = 40;
      await tester.pumpAndSettle();
      expect(_height(tester), closeTo(initial - 40, 1));
    },
  );

  platformTest(
    'keyboard keeps a short form compact above the keyboard',
    (
      tester,
    ) async {
      final h = _Harness(platform: platform);
      await h.open(
        tester,
        page: const BaseBottomSheetPage(
          title: 'Short form',
          child: TextField(),
        ),
      );
      final before = _height(tester);
      await tester.tap(find.byType(TextField));
      tester.view.viewInsets = FakeViewPadding(
        bottom: 250 * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(_height(tester), closeTo(before, 0.01));
      expect(_surfaceRect(tester).left, closeTo(8, 0.01));
      expect(_surfaceRect(tester).right, closeTo(792, 0.01));
      expect(_surfaceRect(tester).bottom, closeTo(350 - bottomGap, 0.01));
      expect(tester.getRect(find.byType(TextField)).bottom, lessThan(350));
      expect(tester.takeException(), isNull);
    },
  );

  platformTest('a fitting form becomes tall only when the keyboard caps it', (
    tester,
  ) async {
    const lastFieldKey = ValueKey('adaptive last field');
    final h = _Harness(platform: platform);
    await h.open(
      tester,
      page: const BaseBottomSheetPage(
        title: 'Adaptive form',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(),
            SizedBox(height: 200),
            TextField(key: lastFieldKey),
          ],
        ),
      ),
    );
    final before = _surfaceRect(tester);
    expect(before.left, greaterThan(0));
    final field = find.byKey(lastFieldKey);
    await tester.tap(field);
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 250 * tester.view.devicePixelRatio,
    );
    await tester.pumpAndSettle();
    final capped = _surfaceRect(tester);
    expect(capped.height, lessThan(before.height));
    expect(capped.left, closeTo(0, 0.01));
    expect(capped.bottom, closeTo(350, 0.01));
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    expect(tester.getRect(field).top, greaterThanOrEqualTo(capped.top));
    expect(tester.getRect(field).bottom, lessThanOrEqualTo(capped.bottom));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(_height(tester), closeTo(before.height, 0.01));
    expect(_surfaceRect(tester).left, closeTo(before.left, 0.01));
    expect(tester.takeException(), isNull);
  });

  platformTest('safe areas and resized viewport bound the expanded page', (
    tester,
  ) async {
    tester.view.padding = FakeViewPadding(
      top: 44 * tester.view.devicePixelRatio,
      bottom: 34 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPadding);
    final h = _Harness(platform: platform);
    await h.open(
      tester,
      page: const BaseBottomSheetPage(
        expand: true,
        child: Text('Full'),
      ),
    );
    var rect = _surfaceRect(tester);
    final expectedTop = platform == TargetPlatform.iOS ? 44.0 : 60.0;
    expect(rect.top, closeTo(expectedTop, 1));
    expect(rect.bottom, closeTo(600, 1));
    expect(
      _surfaceRect(tester).bottom,
      closeTo(600, 1),
    );
    tester.view.physicalSize = Size(
      600 * tester.view.devicePixelRatio,
      400 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpAndSettle();
    rect = _surfaceRect(tester);
    expect(rect.top, closeTo(expectedTop, 1));
    expect(rect.bottom, closeTo(400, 1));
    expect(tester.takeException(), isNull);
  });

  platformTest('incorrect page result type does not mutate the stack', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    final result = h.sheet.push<int>(_page('B', 100));
    await tester.pumpAndSettle();
    expect(() => h.sheet.pop<String>('wrong'), throwsA(isA<TypeError>()));
    expect(h.sheet.canPop, isTrue);
    h.sheet.pop<int>(7);
    await tester.pumpAndSettle();
    expect(await result, 7);
  });

  platformTest('close below another route leaves the newer route intact', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(tester);
    final pageResult = h.sheet.push<int>(_page('B', 100));
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push<void>(
      MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('Another route')),
      ),
    );
    await tester.pumpAndSettle();
    h.sheet.close('completed');
    await tester.pumpAndSettle();
    expect(find.text('Another route'), findsOneWidget);
    expect(await h.result, 'completed');
    expect(await pageResult, isNull);
    expect(tester.takeException(), isNull);
  });
  platformTest('focused last field scrolls above keyboard in a tall form', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(
      tester,
      page: const BaseBottomSheetPage(
        title: 'Tall form',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(),
            SizedBox(height: 800),
            TextField(key: ValueKey('last field')),
          ],
        ),
      ),
    );
    final field = find.byKey(const ValueKey('last field'));
    await tester.ensureVisible(field);
    await tester.tap(field);
    tester.view.viewInsets = FakeViewPadding(
      bottom: 250 * tester.view.devicePixelRatio,
    );
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    final rect = tester.getRect(field);
    expect(rect.bottom, lessThanOrEqualTo(350));
    expect(
      rect.top,
      greaterThanOrEqualTo(
        _surfaceRect(tester).top,
      ),
    );
    expect(tester.takeException(), isNull);
  });

  platformTest('scrolling down mid-list keeps sheet open; top drag dismisses', (
    tester,
  ) async {
    final h = _Harness(platform: platform);
    await h.open(
      tester,
      page: BaseBottomSheetPage(
        title: 'Scroll boundary',
        expand: true,
        scrollable: true,
        child: ListView.builder(
          itemCount: 100,
          itemBuilder: (_, index) => ListTile(title: Text('Item $index')),
        ),
      ),
    );
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    scroll.position.jumpTo(500);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 150));
    await tester.pumpAndSettle();
    expect(h.sheet.isClosed, isFalse);
    expect(scroll.position.pixels, lessThan(500));
    scroll.position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.fling(find.byType(ListView), const Offset(0, 450), 1600);
    await tester.pumpAndSettle();
    expect(h.sheet.isClosed, isTrue);
    expect(await h.result, isNull);
  });
}

class _StatePage extends StatefulWidget {
  const _StatePage({required this.onMount});
  final VoidCallback onMount;
  @override
  State<_StatePage> createState() => _StatePageState();
}

class _StatePageState extends State<_StatePage> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const BaseBottomSheetPage(
    title: 'Stateful',
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [TextField(), SizedBox(height: 1000)],
    ),
  );
}

class _MountCounter extends StatefulWidget {
  const _MountCounter({required this.onMount});
  final VoidCallback onMount;
  @override
  State<_MountCounter> createState() => _MountCounterState();
}

class _MountCounterState extends State<_MountCounter> {
  @override
  void initState() {
    super.initState();
    widget.onMount();
  }

  @override
  Widget build(BuildContext context) => const TextField();
}
