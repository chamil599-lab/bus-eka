import 'package:flutter/material.dart';

import 'passenger_matching.dart';

class PageHeading extends StatelessWidget {
  final String title;
  final String subtitle;
  const PageHeading({super.key, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(subtitle, style: Theme.of(context).textTheme.bodyLarge),
      ],
    ),
  );
}

class InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  const InfoCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 32, color: Colors.green),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(message),
        ],
      ),
    ),
  );
}

class BusArrivalCard extends StatelessWidget {
  final BusArrival arrival;
  final String destination;
  final bool shownOnMap;
  const BusArrivalCard({
    super.key,
    required this.arrival,
    required this.destination,
    this.shownOnMap = false,
  });

  @override
  Widget build(BuildContext context) {
    final estimate = arrival.estimate;
    final label = estimate == null
        ? 'ETA pending'
        : estimate.inSeconds <= 60
        ? 'Due soon'
        : '~${(estimate.inSeconds / 60).ceil()} min';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.directions_bus, color: Colors.green, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    arrival.bus.number,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(label, style: Theme.of(context).textTheme.headlineMedium),
            Text(
              estimate == null
                  ? '${arrival.status}. Destination not yet confirmed.'
                  : '${arrival.status} - Towards $destination',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                const Text('Recent GPS update'),
                if (shownOnMap) const Text('Shown on map'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
