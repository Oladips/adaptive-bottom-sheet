import 'package:adaptive_bottom_sheet/adaptive_bottom_sheet.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const MaterialApp(home: _ExampleHome()));

class _ExampleHome extends StatelessWidget {
  const _ExampleHome();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bottom sheet example')),
    body: Center(
      child: FilledButton(
        onPressed: () async {
          final result = await BaseBottomSheetService.show<String>(
            context: context,
            builder: (_) => const _PreferencesPage(),
          );
          if (!context.mounted || result == null) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Saved preference: $result')),
          );
        },
        child: const Text('Edit preferences'),
      ),
    ),
  );
}

class _PreferencesPage extends StatefulWidget {
  const _PreferencesPage();

  @override
  State<_PreferencesPage> createState() => _PreferencesPageState();
}

class _PreferencesPageState extends State<_PreferencesPage> {
  String _frequency = 'Weekly';
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final sheet = BaseBottomSheetService.of<String>(context);
    return BaseBottomSheetPage(
      title: 'Preferences',
      child: BottomSheetDismissalLock(
        locked: _saving,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              title: const Text('Summary email'),
              subtitle: Text(_frequency),
              trailing: const Icon(Icons.chevron_right),
              onTap: _saving
                  ? null
                  : () async {
                      final frequency = await sheet.push<String>(
                        const _FrequencyPage(),
                      );
                      if (!mounted || frequency == null) return;
                      setState(() => _frequency = frequency);
                    },
            ),
            FilledButton(
              onPressed: _saving
                  ? null
                  : () async {
                      setState(() => _saving = true);
                      await Future<void>.delayed(const Duration(seconds: 1));
                      if (mounted) sheet.close(_frequency);
                    },
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _FrequencyPage extends StatelessWidget {
  const _FrequencyPage();

  @override
  Widget build(BuildContext context) {
    final sheet = BaseBottomSheetService.of<String>(context);
    return BaseBottomSheetPage(
      title: 'Summary frequency',
      showBack: true,
      child: Column(
        children: [
          for (final frequency in ['Daily', 'Weekly', 'Monthly'])
            ListTile(
              title: Text(frequency),
              onTap: () => sheet.pop<String>(frequency),
            ),
        ],
      ),
    );
  }
}
