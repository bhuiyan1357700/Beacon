import 'package:beacon/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('ホーム →「体験」→ 地震を選ぶと緊急モードになる', (tester) async {
    await tester.pumpWidget(const BeaconApp());
    await tester.pumpAndSettle();
    expect(find.text('Beacon'), findsOneWidget);

    await tester.tap(find.text('体験'));
    await tester.pumpAndSettle();
    expect(find.text('災害を選ぶ'), findsOneWidget);

    await tester.tap(find.text('地震'));
    await tester.pumpAndSettle();
    expect(find.text('地震の警報'), findsOneWidget);
  });
}
