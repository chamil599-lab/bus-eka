import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

class RoutePosition {
  final LatLng point;
  final double metres;
  final double distanceFromRoute;
  const RoutePosition(this.point, this.metres, this.distanceFromRoute);
}

/// Projects GPS coordinates onto the saved road, rather than using straight-line ETA.
class PassengerRoute {
  static const id = 'kandy-digana';
  final List<LatLng> points;
  final List<double> _lengths = [0];
  static const _distance = Distance();

  PassengerRoute(this.points) {
    if (points.length < 2) throw ArgumentError('Route needs two points.');
    for (var i = 1; i < points.length; i++) {
      _lengths.add(_lengths.last + _distance(points[i - 1], points[i]));
    }
  }

  double get length => _lengths.last;

  RoutePosition project(LatLng point) {
    RoutePosition? best;
    final scale = math.cos(point.latitudeInRad);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      final dx = (b.longitude - a.longitude) * scale;
      final dy = b.latitude - a.latitude;
      final denominator = dx * dx + dy * dy;
      final t = denominator == 0
          ? 0.0
          : (((point.longitude - a.longitude) * scale * dx +
                        (point.latitude - a.latitude) * dy) /
                    denominator)
                .clamp(0.0, 1.0);
      final snapped = LatLng(
        a.latitude + (b.latitude - a.latitude) * t,
        a.longitude + (b.longitude - a.longitude) * t,
      );
      final distance = _distance(point, snapped);
      if (best == null || distance < best.distanceFromRoute) {
        best = RoutePosition(
          snapped,
          _lengths[i - 1] + (_lengths[i] - _lengths[i - 1]) * t,
          distance,
        );
      }
    }
    return best!;
  }
}

class BusFix {
  final String id;
  final String number;
  final RoutePosition position;
  final DateTime updatedAt;
  const BusFix(this.id, this.number, this.position, this.updatedAt);

  bool isFresh(DateTime now) {
    final age = now.difference(updatedAt);
    return !age.isNegative && age <= const Duration(seconds: 60);
  }
}

class BusArrival {
  final BusFix bus;
  final Duration? estimate;
  final String status;
  const BusArrival(this.bus, this.estimate, this.status);
}

/// Keeps distinct server-timestamped samples; UI refreshes cannot create speed.
class ArrivalTracker {
  final Map<String, List<BusFix>> _samples = {};

  void update(List<BusFix> fixes) {
    final ids = fixes.map((fix) => fix.id).toSet();
    _samples.removeWhere((id, _) => !ids.contains(id));
    for (final fix in fixes) {
      final history = _samples.putIfAbsent(fix.id, () => []);
      if (history.isNotEmpty &&
          !fix.updatedAt.isAfter(history.last.updatedAt)) {
        continue;
      }
      history.removeWhere(
        (old) =>
            fix.updatedAt.difference(old.updatedAt) >
            const Duration(seconds: 60),
      );
      history.add(fix);
    }
  }

  List<BusArrival> match({
    required double pickup,
    required double destination,
    required DateTime now,
  }) {
    if ((destination - pickup).abs() < 100) return [];
    final direction = destination > pickup ? 1 : -1;
    final results = <BusArrival>[];
    for (final history in _samples.values) {
      final fix = history.last;
      if (!fix.isFresh(now) || fix.position.distanceFromRoute > 300) continue;
      final remaining = (pickup - fix.position.metres) * direction;
      if (remaining < -100) continue; // Already passed the pickup.
      if (history.length < 2) {
        results.add(BusArrival(fix, null, 'Checking direction and speed'));
        continue;
      }
      final previous = history[history.length - 2];
      final seconds =
          fix.updatedAt.difference(previous.updatedAt).inMilliseconds / 1000;
      final movement = fix.position.metres - previous.position.metres;
      if (seconds < 5 ||
          previous.position.distanceFromRoute > 300 ||
          movement.abs() < 20) {
        results.add(BusArrival(fix, null, 'Waiting for reliable movement'));
        continue;
      }
      if (movement.sign != direction) continue;
      final speed = movement.abs() / seconds;
      if (speed > 33.33 || speed < 1) {
        results.add(BusArrival(fix, null, 'Arrival estimate unavailable'));
        continue;
      }
      results.add(
        BusArrival(
          fix,
          Duration(seconds: (math.max(0, remaining) / speed).ceil()),
          remaining <= 100 ? 'Near your pickup' : 'Approaching your pickup',
        ),
      );
    }
    results.sort(
      (a, b) => (a.estimate?.inSeconds ?? 1 << 30).compareTo(
        b.estimate?.inSeconds ?? 1 << 30,
      ),
    );
    return results;
  }
}
