import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/app/app.dart';

void main() {
  testWidgets('Noor app renders SignInScreen and launches interactive preview', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: JaanApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Noor'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Send OTP code'), findsOneWidget);
    expect(find.text('Explore Interactive Preview'), findsOneWidget);

    await tester.tap(find.text('Explore Interactive Preview'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Preview'), findsOneWidget);
    expect(find.text('Just finished putting up the lights!'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Saved you a warm cup by the window'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Saved you a warm cup by the window'), findsOneWidget);
  });
}
