import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/app.dart';

void main() {
  testWidgets(
      'Noor opens passwordless name ritual, enters QR/Code pairing, and launches preview',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JaanApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Noor'), findsOneWidget);
    expect(find.text('A quiet room for two.'), findsOneWidget);
    expect(find.text('Continue with Google'), findsNothing);
    expect(find.text('Send OTP code'), findsNothing);

    // Complete 1-step name onboarding into QR/Code Pairing screen
    await tester.enterText(
      find.byKey(const ValueKey('noor_name_input')),
      'Shashank',
    );
    await tester.pump();
    final stepInside = find.text('Step inside');
    await tester.ensureVisible(stepInside);
    await tester.tap(stepInside);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Find each other'), findsOneWidget);
    expect(find.text('My QR Pass'), findsOneWidget);
    expect(find.text('Join Partner'), findsOneWidget);

    // Switch to Join Partner tab to verify QR scanner button & 6-key entry
    await tester.tap(find.text('Join Partner'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("Scan Partner's QR"), findsOneWidget);
    expect(find.text('Join them'), findsOneWidget);

    // Return to My QR Pass and test local pair completion -> Home feed
    await tester.tap(find.text('My QR Pass'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final demoPair = find.text('Try local pair preview (skip waiting)');
    await tester.ensureVisible(demoPair);
    await tester.tap(demoPair);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Just finished putting up the lights!'), findsOneWidget);

    // Toggle Timeline -> Memories wall
    await tester.tap(find.text('Memories'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saved you a warm cup by the window'), findsOneWidget);
  });

  testWidgets('Peek inside first launches instant interactive preview',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JaanApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final peekButton = find.text('Peek inside first');
    await tester.ensureVisible(peekButton);
    await tester.tap(peekButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Preview'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Saved you a warm cup by the window'),
      200,
      scrollable: find.descendant(
        of: find.byKey(const ValueKey('noor_timeline_list')),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text('Saved you a warm cup by the window'), findsOneWidget);
  });
}
