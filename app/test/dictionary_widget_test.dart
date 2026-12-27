import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakar/state/translator_controller.dart';
import 'package:sakar/ui/screens/dictionary_screen.dart';

void main() {
  testWidgets('save, reverse, restore and delete a local dictionary entry', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.runAsync(() => container.read(translatorControllerProvider.notifier).ready);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: DictionaryScreen()),
    ));
    await tester.enterText(find.byType(TextField).first, 'အလုပ်');
    await tester.enterText(find.byType(TextField).last, 'งาน');
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
    await tester.tap(find.byIcon(Icons.swap_horiz));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.delete_outline), findsNothing);
    await tester.tap(find.byIcon(Icons.swap_horiz));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('term:my:th:အလုပ်'), 'งาน');
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(prefs.containsKey('term:my:th:အလုပ်'), isFalse);
  });
}
