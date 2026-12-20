import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:latlong2/latlong.dart';

import 'passenger_matching.dart';
import 'route_map.dart';
import 'ui_components.dart';

class PassengerHomePage extends StatefulWidget {
  const PassengerHomePage({super.key});

  @override
  State<PassengerHomePage> createState() => _PassengerHomePageState();
}

class _PassengerHomePageState extends State<PassengerHomePage> {
  static const _destinations = ['Kandy', 'Digana'];
  final _destinationController = TextEditingController();
  final _tracker = ArrivalTracker();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  Timer? _timer;
  PassengerRoute? _route;
  RoutePosition? _pickup;
  String? _destination;
  bool _startedLoading = false;
  String? _error;
  bool _loading = true;
  bool _waiting = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  void _searchDestination(String query) {
    final normalized = query.trim().toLowerCase();
    String? match;
    for (final name in _destinations) {
      if (name.toLowerCase() == normalized) match = name;
    }
    setState(() {
      if (_destination != match) {
        _pickup = null;
        _waiting = false;
      }
      _destination = match;
    });
    if (match != null && !_startedLoading) {
      _startedLoading = true;
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final raw = jsonDecode(
        await rootBundle.loadString('assets/routes/kandy_digana.json'),
      ) as Map<String, dynamic>;
      final route = PassengerRoute([
        for (final pair in raw['coordinates'] as List)
          LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble()),
      ]);
      if (!mounted) return;
      setState(() => _route = route);
      _subscription = FirebaseFirestore.instance
          .collection('public_buses')
          .where('status', isEqualTo: 'active')
          .snapshots()
          .listen(
            (snapshot) {
              final fixes = <BusFix>[];
              for (final doc in snapshot.docs) {
                final data = doc.data();
                final lat = data['latitude'];
                final lon = data['longitude'];
                final updated = data['locationUpdatedAt'];
                final number = data['busNumber'];
                if (data['routeId'] != PassengerRoute.id ||
                    number is! String ||
                    number.trim().isEmpty ||
                    lat is! num ||
                    lon is! num ||
                    !lat.isFinite ||
                    !lon.isFinite ||
                    lat < -90 ||
                    lat > 90 ||
                    lon < -180 ||
                    lon > 180 ||
                    updated is! Timestamp) {
                  continue;
                }
                fixes.add(
                  BusFix(
                    doc.id,
                    number,
                    route.project(LatLng(lat.toDouble(), lon.toDouble())),
                    updated.toDate(),
                  ),
                );
              }
              if (!mounted) return;
              setState(() {
                _tracker.update(fixes);
                _loading = false;
                _error = null;
              });
            },
            onError: (Object error) {
              if (mounted) {
                setState(() {
                  _error = 'Unable to load live buses. Check your connection.';
                  _loading = false;
                  _tracker.update([]);
                });
              }
            },
          );
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to load the saved route.';
          _loading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _destinationController.dispose();
    _subscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  void _selectPickup(LatLng point) {
    final pickup = _route!.project(point);
    if (pickup.distanceFromRoute > 300) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose a pickup within 300 metres of the blue route.'),
        ),
      );
      return;
    }
    setState(() {
      _pickup = pickup;
      _waiting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final route = _route;
    final pickup = _pickup;
    final destination = _destination == 'Digana' ? route?.length : 0.0;
    final validJourney =
        _destination != null &&
        pickup != null &&
        destination != null &&
        (destination - pickup.metres).abs() >= 100;
    final arrivals = validJourney
        ? _tracker.match(
            pickup: pickup.metres,
            destination: destination,
            now: DateTime.now(),
          )
        : <BusArrival>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bus Eka'),
        actions: [
          if (MediaQuery.textScalerOf(context).scale(16) <= 24)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _tab == 0 ? 'Passenger' : 'Waiting',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade900,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: _tab == 1
              ? [
                  const PageHeading(
                    title: 'Your waiting status',
                    subtitle: 'Keep your journey in one place.',
                  ),
                  InfoCard(
                    icon: _waiting
                        ? Icons.check_circle_outline
                        : Icons.pan_tool_alt_outlined,
                    title: _waiting
                        ? 'You are waiting for a bus'
                        : 'No waiting status yet',
                    message: _waiting
                        ? 'Destination: $_destination. Your pickup is saved for this search. Waiting status is active on this phone only.'
                        : 'Search for a destination and choose your pickup. Then tap "I\'m Waiting" when you are ready.',
                  ),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _tab = 0),
                    icon: const Icon(Icons.search),
                    label: const Text('Back to search'),
                  ),
                ]
              : [
                  Text(
                    'Where are you going?',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _destinationController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => FocusScope.of(context).unfocus(),
                    decoration: InputDecoration(
                      labelText: 'Enter your destination',
                      hintText: 'Search Kandy or Digana',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _destinationController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear destination',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _destinationController.clear();
                                _searchDestination('');
                              },
                            ),
                    ),
                    onChanged: _searchDestination,
                  ),
                  const SizedBox(height: 20),
                  if (_destination == null) ...[
                    if (_destinationController.text.trim().isNotEmpty)
                      for (final name in _destinations.where(
                        (name) => name.toLowerCase().startsWith(
                          _destinationController.text.trim().toLowerCase(),
                        ),
                      ))
                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.location_on_outlined,
                              color: Colors.green,
                            ),
                            title: Text(name),
                            subtitle: const Text('Kandy - Digana route'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              _destinationController.text = name;
                              _searchDestination(name);
                              FocusScope.of(context).unfocus();
                            },
                          ),
                        ),
                    InfoCard(
                      icon: Icons.route_outlined,
                      title: _destinationController.text.trim().isEmpty
                          ? 'Your journey starts here'
                          : 'Find a supported destination',
                      message: _destinationController.text.trim().isEmpty
                          ? 'Type a destination to see its route. Choose a pickup on the map, then check approaching buses.'
                          : 'Search for Kandy or Digana. Select a suggestion or enter the full destination to see its route.',
                    ),
                  ] else ...[
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.route, color: Colors.green),
                        title: const Text('Kandy - Digana'),
                        subtitle: Text('Destination: $_destination'),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                    if (route != null) ...[
                      const Text('Tap the route to choose your pickup'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.trip_origin, size: 20),
                            label: const Text('Kandy'),
                            onPressed: () => _selectPickup(route.points.first),
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.flag_outlined, size: 20),
                            label: const Text('Digana'),
                            onPressed: () => _selectPickup(route.points.last),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      KandyDiganaRouteMap(
                        pickupPoint: pickup?.point,
                        busPoint: arrivals.isEmpty
                            ? null
                            : arrivals.first.bus.position.point,
                        onPickupSelected: _selectPickup,
                      ),
                    ],
                    if (pickup != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text(
                          'Pickup selected on the route',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    const SizedBox(height: 24),
                    Text(
                      'Live bus details',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Arrival estimates are approximate. Traffic and stops can change them.',
                    ),
                    const SizedBox(height: 16),
                    if (_error != null)
                      InfoCard(
                        icon: Icons.wifi_off,
                        title: 'Unable to load buses',
                        message: _error!,
                      )
                    else if (_loading)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: CircularProgressIndicator(
                            semanticsLabel: 'Loading live buses',
                          ),
                        ),
                      )
                    else if (pickup == null)
                      const InfoCard(
                        icon: Icons.person_pin_circle_outlined,
                        title: 'Where will you board?',
                        message: 'Select your pickup on the map to find approaching buses.',
                      )
                    else if (!validJourney)
                      const InfoCard(
                        icon: Icons.info_outline,
                        title: 'Check your pickup',
                        message: 'Choose a pickup before your destination.',
                      )
                    else if (arrivals.isEmpty)
                      const InfoCard(
                        icon: Icons.directions_bus_outlined,
                        title: 'No approaching buses yet',
                        message: 'No buses have recent GPS updates for this journey. This list updates automatically.',
                      )
                    else
                      for (var i = 0; i < arrivals.length; i++)
                        BusArrivalCard(
                          arrival: arrivals[i],
                          destination: _destination!,
                          shownOnMap: i == 0,
                        ),
                  ],
                ],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ElevatedButton.icon(
                  onPressed: validJourney
                      ? () => setState(() => _waiting = !_waiting)
                      : null,
                  style: _waiting
                      ? ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.black,
                        )
                      : null,
                  icon: Icon(
                    _waiting ? Icons.check_circle : Icons.pan_tool_alt,
                  ),
                  label: Text(_waiting ? 'Cancel waiting' : "I'm Waiting"),
                ),
                if (_waiting)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Waiting confirmed on this phone',
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
          NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
              NavigationDestination(
                icon: Icon(Icons.pan_tool_alt_outlined),
                selectedIcon: Icon(Icons.pan_tool_alt),
                label: 'Waiting',
              ),
            ],
          ),
        ],
      ),
    );
  }
}
