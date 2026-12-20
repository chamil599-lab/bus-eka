import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

// Kandy - Digana road geometry is bundled as a GeoJSON geometry asset.
// GeoJSON coordinates are [longitude, latitude]; Flutter LatLng uses
// (latitude, longitude).
class KandyDiganaRouteMap extends StatefulWidget {
  final LatLng? busPoint;
  final LatLng? pickupPoint;
  final ValueChanged<LatLng>? onPickupSelected;

  const KandyDiganaRouteMap({
    super.key,
    this.busPoint,
    this.pickupPoint,
    this.onPickupSelected,
  });

  @override
  State<KandyDiganaRouteMap> createState() => _KandyDiganaRouteMapState();
}

class _KandyDiganaRouteMapState extends State<KandyDiganaRouteMap> {
  final _mapController = MapController();
  late final Future<List<LatLng>> _routePoints = _loadRoutePoints();

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<List<LatLng>> _loadRoutePoints() async {
    final raw = await rootBundle.loadString('assets/routes/kandy_digana.json');
    final geometry = jsonDecode(raw) as Map<String, dynamic>;
    if (geometry['type'] != 'LineString') {
      throw const FormatException('Expected a GeoJSON LineString.');
    }
    final coordinates = geometry['coordinates'] as List<dynamic>;
    final points = <LatLng>[];
    for (final coordinate in coordinates) {
      final pair = coordinate as List<dynamic>;
      if (pair.length < 2 || pair[0] is! num || pair[1] is! num) {
        throw const FormatException('Invalid route coordinate.');
      }
      final longitude = (pair[0] as num).toDouble();
      final latitude = (pair[1] as num).toDouble();
      if (latitude < -90 ||
          latitude > 90 ||
          longitude < -180 ||
          longitude > 180) {
        throw const FormatException('Route coordinate out of range.');
      }
      points.add(LatLng(latitude, longitude));
    }
    if (points.length < 2) {
      throw const FormatException('Route must contain at least two points.');
    }
    return points;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LatLng>>(
      future: _routePoints,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Text('Could not load Kandy - Digana route: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 280,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final route = snapshot.data!;
        final markers = <Marker>[
          if (widget.pickupPoint != null)
            Marker(
              point: widget.pickupPoint!,
              width: 40,
              height: 40,
              child: const Icon(
                Icons.person_pin_circle,
                color: Colors.purple,
                size: 38,
              ),
            ),
          Marker(
            point: route.first,
            width: 38,
            height: 38,
            child: const Icon(Icons.trip_origin, color: Colors.blue, size: 30),
          ),
          Marker(
            point: route.last,
            width: 38,
            height: 38,
            child: const Icon(Icons.flag, color: Colors.red, size: 30),
          ),
          if (widget.busPoint != null)
            Marker(
              point: widget.busPoint!,
              width: 56,
              height: 56,
              child: Tooltip(
                message: 'Live bus',
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.green,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.directions_bus,
                    color: Colors.white,
                    size: 34,
                  ),
                ),
              ),
            ),
        ];
        return SizedBox(
          height: (MediaQuery.sizeOf(context).height * 0.4).clamp(300.0, 440.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    onTap: (_, point) => widget.onPickupSelected?.call(point),
                    initialCameraFit: CameraFit.coordinates(
                      coordinates: route,
                      padding: const EdgeInsets.all(28),
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.bus_eka',
                    ),
                    PolylineLayer(
                      polylines: [
                        Polyline(
                          points: route,
                          color: Colors.blue,
                          strokeWidth: 5,
                        ),
                      ],
                    ),
                    MarkerLayer(markers: markers),
                  ],
                ),
                Positioned(
                  bottom: 8,
                  left: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Card(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Zoom in',
                          icon: const Icon(Icons.add),
                          onPressed: () => _mapController.move(
                            _mapController.camera.center,
                            (_mapController.camera.zoom + 1).clamp(3.0, 18.0),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Zoom out',
                          icon: const Icon(Icons.remove),
                          onPressed: () => _mapController.move(
                            _mapController.camera.center,
                            (_mapController.camera.zoom - 1).clamp(3.0, 18.0),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Show full route',
                          icon: const Icon(Icons.fit_screen),
                          onPressed: () => _mapController.fitCamera(
                            CameraFit.coordinates(
                              coordinates: route,
                              padding: const EdgeInsets.all(40),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
