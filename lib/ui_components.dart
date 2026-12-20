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
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          arrival.bus.number.startsWith('Bus ')
              ? arrival.bus.number
              : 'Bus ${arrival.bus.number}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          estimate == null
              ? 'Direction not confirmed'
              : 'To your pickup · Towards $destination',
        ),
      ],
    );
    final time = Text(
      label,
      style: Theme.of(context).textTheme.headlineMedium
          ?.copyWith(color: Colors.green.shade800),
    );
    final busIcon = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.directions_bus, color: Colors.green, size: 34),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final compact =
                    constraints.maxWidth >= 280 &&
                    MediaQuery.textScalerOf(context).scale(16) <= 22;
                if (compact) {
                  return Row(
                    children: [
                      busIcon,
                      const SizedBox(width: 12),
                      Expanded(child: details),
                      const SizedBox(width: 12),
                      Flexible(child: time),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        busIcon,
                        const SizedBox(width: 12),
                        Expanded(child: details),
                      ],
                    ),
                    const SizedBox(height: 12),
                    time,
                  ],
                );
              },
            ),
            if (estimate == null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '${arrival.status}. Destination not yet confirmed.',
                ),
              ),
            if (shownOnMap)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('Shown on map', style: TextStyle(fontSize: 13)),
              ),
          ],
        ),
      ),
    );
  }
}
