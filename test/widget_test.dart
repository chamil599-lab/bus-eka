import 'package:flutter_test/flutter_test.dart';
import 'package:bus_eka/main.dart';

void main() {
  testWidgets('Role selection offers passenger and conductor entry', (
    tester,
  ) async {
    await tester.pumpWidget(const BusEkaApp());
    expect(find.text('Welcome to Bus Eka'), findsOneWidget);
    expect(find.text('Passenger'), findsOneWidget);
    expect(find.text('Conductor'), findsOneWidget);
  });
}
