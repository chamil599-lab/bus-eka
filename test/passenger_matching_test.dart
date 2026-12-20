import 'package:bus_eka/passenger_matching.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final now = DateTime.utc(2026, 12, 20, 12);
  BusFix fix(String id, double metres, int age, {double offRoute = 0}) =>
      BusFix(
        id,
        id,
        RoutePosition(const LatLng(7, 80), metres, offRoute),
        now.subtract(Duration(seconds: age)),
      );

  List<BusArrival> match(
    ArrivalTracker tracker, {
    double pickup = 1000,
    double destination = 2000,
  }) => tracker.match(pickup: pickup, destination: destination, now: now);

  test('Projection follows bent roads and handles duplicate points', () {
    final route = PassengerRoute([
      const LatLng(7, 80),
      const LatLng(7, 80),
      const LatLng(7.01, 80),
      const LatLng(7.01, 80.01),
    ]);
    final position = route.project(const LatLng(7.01, 80.005));
    expect(position.distanceFromRoute, lessThan(1));
    expect(position.metres, greaterThan(1600));
    expect(position.metres, lessThan(route.length));
  });

  test('First GPS fix cannot confirm destination or estimate speed', () {
    final tracker = ArrivalTracker()..update([fix('bus', 500, 0)]);
    expect(match(tracker).single.estimate, isNull);
  });

  test(
    'Estimates road distance divided by observed speed and sorts arrivals',
    () {
      final tracker = ArrivalTracker()
        ..update([fix('far', 200, 20), fix('near', 600, 20)])
        ..update([fix('far', 400, 0), fix('near', 800, 0)]);
      expect(match(tracker).map((a) => a.bus.id), ['near', 'far']);
      expect(match(tracker).first.estimate, const Duration(seconds: 20));
    },
  );

  test('Reverse travel matches only the reverse journey', () {
    final tracker = ArrivalTracker()
      ..update([fix('bus', 1800, 20)])
      ..update([fix('bus', 1600, 0)]);
    expect(match(tracker), isEmpty);
    expect(
      match(tracker, destination: 0).single.estimate,
      const Duration(seconds: 60),
    );
  });

  test('Passed pickup, stale, future and off-route GPS are excluded', () {
    for (final bus in [
      fix('passed', 1200, 0),
      fix('stale', 500, 61),
      fix('future', 500, -1),
      fix('off', 500, 0, offRoute: 301),
    ]) {
      final tracker = ArrivalTracker()..update([bus]);
      expect(match(tracker), isEmpty);
    }
  });

  test(
    'Repeated fixes do not create movement; stopped buses have no estimate',
    () {
      final tracker = ArrivalTracker()
        ..update([fix('bus', 500, 20)])
        ..update([fix('bus', 500, 20)])
        ..update([fix('bus', 505, 0)]);
      expect(match(tracker).single.estimate, isNull);
    },
  );

  test('Disappearance and long gaps discard old motion', () {
    final tracker = ArrivalTracker()
      ..update([fix('bus', 100, 80)])
      ..update([fix('bus', 500, 0)]);
    expect(match(tracker).single.estimate, isNull);
    tracker.update([]);
    expect(match(tracker), isEmpty);
  });

  test('Implausible speed and identical pickup/destination have no ETA', () {
    final tracker = ArrivalTracker()
      ..update([fix('bus', 0, 10)])
      ..update([fix('bus', 900, 0)]);
    expect(match(tracker).single.estimate, isNull);
    expect(match(tracker, destination: 1000), isEmpty);
  });
}
