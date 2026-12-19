import 'package:flutter_test/flutter_test.dart';
import 'package:final_project/main.dart';

void main() {
  testWidgets('NightModeApp builds', (WidgetTester tester) async {
    await tester.pumpWidget(const NightModeApp());
    expect(find.byType(NightModeApp), findsOneWidget);
  });
}
