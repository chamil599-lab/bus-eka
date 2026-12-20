import 'package:bus_eka/app_theme.dart';
import 'package:bus_eka/conductor_login_page.dart';
import 'package:bus_eka/main.dart';
import 'package:bus_eka/passenger_home_page.dart';
import 'package:bus_eka/passenger_matching.dart';
import 'package:bus_eka/route_map.dart';
import 'package:bus_eka/ui_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

Widget screen(Widget child, {double textScale = 1}) => MaterialApp(
  theme: buildAppTheme(),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context)
        .copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: child,
);

void main() {
  testWidgets(
    'Passenger search hides routes for empty, partial and unsupported destinations',
    (tester) async {
      await tester.pumpWidget(screen(const PassengerHomePage()));
      expect(find.byType(KandyDiganaRouteMap), findsNothing);
      expect(find.text('Your journey starts here'), findsOneWidget);
      final waiting = tester.widget<ElevatedButton>(
        find.byType(ElevatedButton),
      );
      expect(waiting.onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'di');
      await tester.pump();
      expect(find.text('Digana'), findsOneWidget);
      expect(find.byType(KandyDiganaRouteMap), findsNothing);
      await tester.enterText(find.byType(TextField), 'Teldeniya');
      await tester.pump();
      expect(find.text('Digana'), findsNothing);
      expect(find.byType(KandyDiganaRouteMap), findsNothing);
      await tester.tap(find.byTooltip('Clear destination'));
      await tester.pump();
      expect(find.text('Your journey starts here'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Waiting navigation works without losing destination search', (
    tester,
  ) async {
    await tester.pumpWidget(screen(const PassengerHomePage()));
    await tester.enterText(find.byType(TextField), 'ka');
    await tester.pump();
    await tester.tap(find.text('Waiting'));
    await tester.pumpAndSettle();
    expect(find.text('No waiting status yet'), findsOneWidget);
    await tester.tap(find.text('Back to search'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'ka',
    );
    expect(find.text('Kandy'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Login supports password visibility and missing credential feedback',
    (tester) async {
      await tester.pumpWidget(screen(const ConductorLoginPage()));
      final fields = find.byType(TextField);
      expect(tester.widget<TextField>(fields.last).obscureText, isTrue);
      await tester.ensureVisible(find.byTooltip('Show password'));
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(tester.widget<TextField>(fields.last).obscureText, isFalse);
      await tester.ensureVisible(find.text('Sign In'));
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(find.text('Please enter email and password.'), findsOneWidget);
    },
  );

  testWidgets(
    'Role screens stay scrollable on small displays with large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(screen(const RoleSelectionPage(), textScale: 2));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Conductor'));
      await tester.tap(find.text('Conductor'));
      await tester.pumpAndSettle();
      expect(find.text('Conductor Sign In'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Sign In'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Passenger navigation and waiting button fit enlarged text', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(screen(const PassengerHomePage(), textScale: 2));
    expect(tester.takeException(), isNull);
    expect(find.text("I'm Waiting"), findsOneWidget);
    await tester.tap(find.text('Waiting'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Bus details wrap long numbers and show estimated or pending arrival',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final bus = BusFix(
        'bus',
        'BUS-NUMBER-LONG-12345',
        const RoutePosition(LatLng(7.29, 80.73), 500, 0),
        DateTime.now(),
      );
      await tester.pumpWidget(
        screen(
          Scaffold(
            body: SingleChildScrollView(
              child: BusArrivalCard(
                arrival: BusArrival(
                  bus,
                  const Duration(minutes: 5),
                  'Approaching your pickup',
                ),
                destination: 'Digana',
                shownOnMap: true,
              ),
            ),
          ),
          textScale: 2,
        ),
      );
      expect(find.text('~5 min'), findsOneWidget);
      expect(find.text('Shown on map'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        screen(
          Scaffold(
            body: BusArrivalCard(
              arrival: BusArrival(bus, null, 'Checking direction and speed'),
              destination: 'Digana',
            ),
          ),
        ),
      );
      expect(find.text('ETA pending'), findsOneWidget);
      expect(
        find.textContaining('Destination not yet confirmed'),
        findsOneWidget,
      );
    },
  );
}
