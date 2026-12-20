import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import 'ui_components.dart';

/// Presentation only; trip actions and live GPS remain in the dashboard state.
class ConductorDashboardView extends StatelessWidget {
  final String name;
  final String route;
  final String busNumber;
  final bool hasActiveTrip;
  final bool isSaving;
  final bool isGettingLocation;
  final bool sharingLocation;
  final String gpsStatus;
  final Position? position;
  final Widget routeMap;
  final VoidCallback onTripAction;
  final VoidCallback onGetLocation;

  const ConductorDashboardView({
    super.key,
    required this.name,
    required this.route,
    required this.busNumber,
    required this.hasActiveTrip,
    required this.isSaving,
    required this.isGettingLocation,
    required this.sharingLocation,
    required this.gpsStatus,
    required this.routeMap,
    required this.onTripAction,
    required this.onGetLocation,
    this.position,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        PageHeading(
          title: 'Welcome, $name',
          subtitle: hasActiveTrip
              ? 'Your trip is active'
              : 'Ready to start your trip?',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _summaryRow(context, Icons.route, route),
                const SizedBox(height: 16),
                _summaryRow(context, Icons.directions_bus, 'Bus $busNumber'),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1),
                ),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: (hasActiveTrip ? Colors.green : Colors.orange)
                            .withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        hasActiveTrip ? 'Trip active' : 'Trip not started',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.gps_fixed,
                          color: sharingLocation ? Colors.green : Colors.orange,
                          size: 22,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            sharingLocation
                                ? 'Location sharing on'
                                : hasActiveTrip
                                ? 'Waiting for GPS'
                                : 'Location sharing off',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        routeMap,
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: Icon(
              Icons.location_on,
              color: sharingLocation ? Colors.green : Colors.orange,
            ),
            title: Text(
              sharingLocation
                  ? 'GPS location shared'
                  : hasActiveTrip
                  ? 'Waiting for a location update'
                  : 'Location sharing off',
            ),
          ),
        ),
        Card(
          child: ExpansionTile(
            title: const Text('Location details'),
            childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(gpsStatus),
              if (position != null) ...[
                const SizedBox(height: 8),
                Text('Latitude: ${position!.latitude}'),
                Text('Longitude: ${position!.longitude}'),
                Text(
                  'Accuracy: ${position!.accuracy.toStringAsFixed(1)} metres',
                ),
              ],
              const SizedBox(height: 12),
              const Text(
                'Keep this dashboard open during your trip. Location sharing depends on your phone permissions and battery settings.',
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: isGettingLocation ? null : onGetLocation,
                icon: const Icon(Icons.my_location),
                label: Text(
                  isGettingLocation
                      ? 'Getting location...'
                      : 'Get Current Location',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        ElevatedButton.icon(
          onPressed: isSaving ? null : onTripAction,
          style: ElevatedButton.styleFrom(
            backgroundColor: hasActiveTrip ? Colors.red : Colors.green,
            foregroundColor: Colors.white,
          ),
          icon: Icon(hasActiveTrip ? Icons.stop : Icons.play_arrow),
          label: Text(
            isSaving
                ? 'Saving...'
                : hasActiveTrip
                ? 'End Trip'
                : 'Start Trip',
          ),
        ),
        const SizedBox(height: 12),
      ],
    ),
  );

  Widget _summaryRow(BuildContext context, IconData icon, String text) => Row(
    children: [
      Icon(
        icon,
        size: 28,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 16),
      Expanded(
        child: Text(text, style: Theme.of(context).textTheme.titleLarge),
      ),
    ],
  );
}
