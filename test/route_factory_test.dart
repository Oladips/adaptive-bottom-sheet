import 'package:adaptive_bottom_sheet/adaptive_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('created routes preserve typed results and local navigation', (
    tester,
  ) async {
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.of(context).push<String>(
                  BaseBottomSheetService.createRoute<String>(
                    context: context,
                    builder: (context) => BaseBottomSheetPage(
                      child: TextButton(
                        onPressed: () =>
                            BaseBottomSheetService.of<String>(context)
                                .close('selected'),
                        child: const Text('Complete'),
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Open route'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open route'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete'));
    await tester.pumpAndSettle();
    expect(result, 'selected');
    expect(find.text('Complete'), findsNothing);
  });
}
