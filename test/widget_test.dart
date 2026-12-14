import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/app.dart';

void main() {
  testWidgets(
      'Noor UI V2 opens passwordless welcome, QR countdown & join tabs, week strip, and drawing pad',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JaanApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Noor'), findsOneWidget);
    expect(find.text('A quiet room for two.'), findsOneWidget);
    expect(find.text('Only your partner sees this.'), findsOneWidget);
    expect(find.text('Just looking? Peek inside'), findsOneWidget);

    // Inline validation when tapping real primary button with empty name
    await tester.tap(find.text('Step inside'));
    await tester.pump();
    expect(find.text('Tell them what to call you.'), findsOneWidget);

    // Complete 1-step name onboarding into QR/Code Pairing screen
    await tester.enterText(
      find.byKey(const ValueKey('noor_name_input')),
      'Shashank',
    );
    await tester.pump();
    await tester.tap(find.text('Step inside'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Find each other'), findsOneWidget);
    expect(find.text('My QR pass'), findsOneWidget);
    expect(find.text('Join partner'), findsOneWidget);
    expect(find.text('Edit name'), findsOneWidget);
    expect(find.text('Waiting quietly for them...'), findsOneWidget);

    // Switch to Join partner tab
    await tester.tap(find.text('Join partner'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text("Scan partner's QR"), findsOneWidget);
    expect(find.text('Join them'), findsOneWidget);

    // Return to My QR pass and test local pair completion -> Widget Home
    await tester.tap(find.text('My QR pass'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final demoPair = find.text('Try local pair preview (skip waiting)');
    await tester.ensureVisible(demoPair);
    await tester.tap(demoPair);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Widget live'), findsOneWidget);
    expect(find.text('THIS WEEK'), findsOneWidget);
    expect(find.text('Send photo'), findsOneWidget);
    expect(find.text('Draw'), findsOneWidget);
    expect(find.text('Pinned a little sketch to your widget'), findsOneWidget);

    // Open Draw studio and verify UI V2 copy & stamps
    await tester.tap(find.text('Draw'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Draw a note'), findsOneWidget);
    expect(find.text('Send to her widget'), findsOneWidget);
    expect(
      find.text("She'll see this on her widget the moment you send it."),
      findsOneWidget,
    );
  });

  testWidgets('Just looking link launches instant interactive widget preview',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JaanApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    final peekButton = find.text('Just looking? Peek inside');
    await tester.ensureVisible(peekButton);
    await tester.tap(peekButton);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Pinned a little sketch to your widget'), findsOneWidget);
  });
}
