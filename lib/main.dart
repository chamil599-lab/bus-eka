import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'firebase_options.dart';
import 'conductor_login_page.dart';

// ==========================================
// MAIN - FIREBASE INITIALIZATION
// ==========================================

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(const BusEkaApp());
}

// ==========================================
// BUS EKA APPLICATION
// ==========================================

class BusEkaApp extends StatelessWidget {
  const BusEkaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bus Eka',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const RoleSelectionPage(),
    );
  }
}

// ==========================================
// ROLE SELECTION SCREEN
// ==========================================

class RoleSelectionPage extends StatelessWidget {
  const RoleSelectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bus Eka'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.directions_bus, size: 90, color: Colors.green),

              const SizedBox(height: 20),

              const Text(
                'Welcome to Bus Eka',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 40),

              // PASSENGER BUTTON
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.person),
                  label: const Text('Passenger'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PassengerHomePage(),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 20),

              // CONDUCTOR BUTTON
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.directions_bus),
                  label: const Text('Conductor'),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const ConductorLoginPage(),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// PASSENGER HOME SCREEN
// ==========================================

class PassengerHomePage extends StatefulWidget {
  const PassengerHomePage({super.key});

  @override
  State<PassengerHomePage> createState() => _PassengerHomePageState();
}

class _PassengerHomePageState extends State<PassengerHomePage> {
  bool isWaiting = false;
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _publicBuses;
  Timer? _freshnessTimer;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _publicBuses = FirebaseFirestore.instance
        .collection('public_buses')
        .where('status', isEqualTo: 'active')
        .snapshots();
    _freshnessTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _freshnessTimer?.cancel();
    super.dispose();
  }

  void toggleWaiting() {
    setState(() => isWaiting = !isWaiting);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isWaiting ? 'Waiting confirmed!' : 'Waiting cancelled.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Passenger'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Where are you going?',
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          const TextField(
            decoration: InputDecoration(
              labelText: 'Enter your destination',
              prefixIcon: Icon(Icons.location_on),
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Live Buses Â· Kandyâ€“Digana Pilot',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _publicBuses,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Unable to load public bus locations.');
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final freshBuses = snapshot.data!.docs.where((doc) {
                final data = doc.data();
                final lat = data['latitude'];
                final lon = data['longitude'];
                final updated = data['locationUpdatedAt'];
                if (data['routeId'] != 'kandy-digana' ||
                    data['busNumber'] is! String ||
                    lat is! num ||
                    lon is! num ||
                    !lat.isFinite ||
                    !lon.isFinite ||
                    lat < -90 ||
                    lat > 90 ||
                    lon < -180 ||
                    lon > 180 ||
                    updated is! Timestamp) {
                  return false;
                }
                final age = DateTime.now().difference(updated.toDate());
                return age <= const Duration(seconds: 60);
              }).toList();

              if (freshBuses.isEmpty) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const KandyDiganaRouteMap(),
                    const SizedBox(height: 8),
                    const Text('No live buses with recent GPS updates.'),
                  ],
                );
              }

              // The pilot displays the first fresh bus on the route map.
              final bus = freshBuses.first.data();
              final point = LatLng(
                (bus['latitude'] as num).toDouble(),
                (bus['longitude'] as num).toDouble(),
              );
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KandyDiganaRouteMap(busPoint: point),
                  const SizedBox(height: 8),
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.directions_bus,
                        color: Colors.green,
                        size: 36,
                      ),
                      title: Text(bus['busNumber'] as String),
                      subtitle: const Text('Live GPS Â· Kandyâ€“Digana'),
                    ),
                  ),
                  if (freshBuses.length > 1)
                    Text(
                      '${freshBuses.length} live buses available; '
                      'showing one on the pilot map.',
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          const Text('Â© OpenStreetMap contributors'),
          const SizedBox(height: 24),
          SizedBox(
            height: 55,
            child: ElevatedButton.icon(
              onPressed: toggleWaiting,
              icon: Icon(isWaiting ? Icons.check_circle : Icons.pan_tool_alt),
              label: Text(isWaiting ? 'Waiting Confirmed' : "I'm Waiting"),
              style: ElevatedButton.styleFrom(
                backgroundColor: isWaiting ? Colors.orange : Colors.green,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          if (isWaiting)
            const Padding(
              padding: EdgeInsets.only(top: 15),
              child: Text(
                'Your waiting status is active on this phone only.',
                style: TextStyle(color: Colors.green),
              ),
            ),
        ],
      ),
    );
  }
}

// ==========================================
// CONDUCTOR DASHBOARD - FIRESTORE TRIPS
// ==========================================

class ConductorHomePage extends StatefulWidget {
  const ConductorHomePage({super.key});

  @override
  State<ConductorHomePage> createState() => _ConductorHomePageState();
}

class _ConductorHomePageState extends State<ConductorHomePage>
    with WidgetsBindingObserver {
  bool isSaving = false;
  bool isGettingLocation = false;
  Position? currentPosition;
  StreamSubscription<Position>? _gpsSubscription;
  Timer? _gpsPollTimer;
  bool _gpsPollInProgress = false;
  String? _trackingTripId;
  bool _uploading = false;
  bool _startingGps = false;
  String? _permissionRejectedTrip;
  DateTime? _lastUploadAttempt;
  String _gpsStatus = 'GPS sharing is off.';
  AppLifecycleState _appState = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appState = state;

    if (mounted && state == AppLifecycleState.resumed) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopGps();
    super.dispose();
  }

  void _stopGps() {
    _gpsPollTimer?.cancel();
    _gpsPollTimer = null;
    _gpsSubscription?.cancel();
    _gpsSubscription = null;
    _trackingTripId = null;
  }

  Future<bool> _ensureLocationPermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      showMessage('Enable Location on your phone.', error: true);
      return false;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      showMessage('Location permission is required.', error: true);
      return false;
    }
    return true;
  }

  Future<void> _startGps(String tripId) async {
    if (_startingGps ||
        _permissionRejectedTrip == tripId ||
        _trackingTripId == tripId ||
        _appState != AppLifecycleState.resumed) {
      return;
    }
    _startingGps = true;
    _stopGps();
    _trackingTripId = tripId;
    if (!await _ensureLocationPermission()) {
      _trackingTripId = null;
      _permissionRejectedTrip = tripId;
      _startingGps = false;
      if (mounted) setState(() => _gpsStatus = 'GPS permission unavailable.');
      return;
    }
    _startingGps = false;
    if (!mounted || _trackingTripId != tripId) {
      return;
    }
    setState(() => _gpsStatus = 'Listening for GPS updates...');

    // Get the first GPS position immediately.
    // The existing GPS stream continues afterward.
    try {
      final firstPosition = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (mounted && _trackingTripId == tripId) {
        await _uploadLocation(tripId, firstPosition);
      }
    } catch (error) {
      if (mounted && _trackingTripId == tripId) {
        setState(() => _gpsStatus = 'Initial GPS error: $error');
      }
    }
    _gpsSubscription =
        Geolocator.getPositionStream(
          locationSettings: AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
            intervalDuration: const Duration(seconds: 10),
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Bus Eka - Live GPS Tracking',
              notificationText: 'Your bus location is being shared while your trip is active.',
              enableWakeLock: true,
              setOngoing: true,
            ),
          ),
        ).listen(
          (position) => _uploadLocation(tripId, position),
          onError: (Object error) {
            if (mounted) {
              setState(() => _gpsStatus = 'GPS stream error: $error');
            }
            // Keep the fallback GPS polling timer running.
          },
        );
    _startGpsPolling(tripId);
  }

  void _startGpsPolling(String tripId) {
    _gpsPollTimer?.cancel();

    _gpsPollTimer = Timer.periodic(const Duration(seconds: 20), (_) async {
      if (!mounted ||
          _trackingTripId != tripId ||
          _gpsPollInProgress ||
          _uploading) {
        return;
      }

      _gpsPollInProgress = true;

      try {
        final position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );

        if (mounted && _trackingTripId == tripId) {
          await _uploadLocation(tripId, position);
        }
      } catch (error) {
        if (mounted && _trackingTripId == tripId) {
          setState(() => _gpsStatus = 'GPS polling error: $error');
        }
      } finally {
        _gpsPollInProgress = false;
      }
    });
  }

  Future<void> _uploadLocation(String tripId, Position position) async {
    if (!mounted || _trackingTripId != tripId || _uploading) return;
    if (!position.latitude.isFinite ||
        !position.longitude.isFinite ||
        !position.accuracy.isFinite ||
        position.accuracy < 0 ||
        position.latitude < -90 ||
        position.latitude > 90 ||
        position.longitude < -180 ||
        position.longitude > 180) {
      return;
    }

    final now = DateTime.now();
    if (_lastUploadAttempt != null &&
        now.difference(_lastUploadAttempt!) < const Duration(seconds: 10)) {
      return;
    }
    _lastUploadAttempt = now;
    _uploading = true;
    setState(() => currentPosition = position);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw StateError('Conductor is not signed in.');
      final db = FirebaseFirestore.instance;
      final tripRef = db.collection('trips').doc(tripId);
      final publicRef = db.collection('public_buses').doc(tripId);
      debugPrint('BUS EKA GPS: Starting Firestore trip read');
      final tripSnapshot = await tripRef.get();
      debugPrint('BUS EKA GPS: Firestore trip read completed');
      final trip = tripSnapshot.data();
      if (trip == null ||
          trip['status'] != 'active' ||
          trip['conductorId'] != user.uid) {
        _stopGps();
        if (mounted) setState(() => _gpsStatus = 'No active trip to publish.');
        return;
      }
      if (!mounted || _trackingTripId != tripId) return;

      final gpsData = <String, dynamic>{
        'latitude': position.latitude,
        'longitude': position.longitude,
        'accuracy': position.accuracy,
        'locationUpdatedAt': FieldValue.serverTimestamp(),
      };
      final batch = db.batch();
      batch.update(tripRef, gpsData);
      batch.set(publicRef, <String, dynamic>{
        'conductorId': user.uid,
        'busNumber': trip['busNumber'],
        'routeId': trip['routeId'],
        'status': 'active',
        'latitude': position.latitude,
        'longitude': position.longitude,
        'locationUpdatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
      if (mounted && _trackingTripId == tripId) {
        setState(() => _gpsStatus = 'GPS published to Firestore.');
      }
    } catch (error) {
      if (mounted && _trackingTripId == tripId) {
        setState(() => _gpsStatus = 'GPS publish failed: $error');
      }
    } finally {
      _uploading = false;
    }
  }

  void _syncTracking(String? tripId) {
    if (!mounted) return;

    // Stop GPS when there is no active trip.
    if (tripId == null) {
      _permissionRejectedTrip = null;

      if (_trackingTripId != null) {
        _stopGps();
        _gpsStatus = 'GPS sharing is off.';
      }
      return;
    }

    // Keep the existing GPS stream running when the app is minimized.
    if (_trackingTripId == tripId) {
      return;
    }

    // Start a new GPS stream only while the app is visible.
    if (_appState == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _appState == AppLifecycleState.resumed) {
          _startGps(tripId);
        }
      });
    }
  }

  Future<void> getCurrentLocation() async {
    if (isGettingLocation) return;
    setState(() => isGettingLocation = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        showMessage('Turn on Location in your phone settings.', error: true);
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        showMessage('Location permission was denied.', error: true);
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        showMessage(
          'Location permission is permanently denied. Enable it in app settings.',
          error: true,
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (!mounted) return;
      setState(() => currentPosition = position);
      showMessage('GPS location received successfully.');
    } catch (e) {
      showMessage('Unable to get GPS location: $e', error: true);
    } finally {
      if (mounted) setState(() => isGettingLocation = false);
    }
  }

  void showMessage(String message, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> startTrip(String busNumber, String routeId) async {
    if (isSaving) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    setState(() => isSaving = true);

    try {
      await FirebaseFirestore.instance.collection('trips').add({
        'conductorId': user.uid,
        'busNumber': busNumber,
        'routeId': routeId,
        'status': 'active',
        'startedAt': FieldValue.serverTimestamp(),
        'endedAt': null,
      });

      showMessage('Trip started successfully!');
    } on FirebaseException catch (e) {
      showMessage('Unable to start trip: ${e.message ?? e.code}', error: true);
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Future<void> endTrip(String tripId) async {
    if (isSaving) return;
    setState(() => isSaving = true);
    _stopGps();

    try {
      final db = FirebaseFirestore.instance;
      final tripRef = db.collection('trips').doc(tripId);
      final publicRef = db.collection('public_buses').doc(tripId);
      final publicSnapshot = await publicRef.get();
      final batch = db.batch();
      batch.update(tripRef, {
        'status': 'ended',
        'endedAt': FieldValue.serverTimestamp(),
      });
      if (publicSnapshot.exists) batch.delete(publicRef);
      await batch.commit();
      showMessage('Trip ended successfully!');
    } on FirebaseException catch (e) {
      showMessage('Unable to end trip: ${e.message ?? e.code}', error: true);
    } catch (e) {
      showMessage('Unable to end trip: $e', error: true);
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Please sign in as a conductor.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Conductor Dashboard'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('conductors')
            .doc(user.uid)
            .snapshots(),
        builder: (context, conductorSnapshot) {
          if (conductorSnapshot.hasError) {
            return const Center(child: Text('Unable to load conductor data.'));
          }

          if (!conductorSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final conductorData = conductorSnapshot.data!.data();

          if (conductorData == null || conductorData['approved'] != true) {
            return const Center(child: Text('Conductor is not approved.'));
          }

          final name = conductorData['name'] as String? ?? 'Conductor';
          final busNumber = conductorData['busNumber'] as String? ?? '';
          final routeId = conductorData['routeId'] as String? ?? '';

          // Listen to this conductor's active trips.
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('trips')
                .where('conductorId', isEqualTo: user.uid)
                .where('status', isEqualTo: 'active')
                .snapshots(),
            builder: (context, tripSnapshot) {
              if (tripSnapshot.hasError) {
                return Center(
                  child: Text('Unable to load trips: ${tripSnapshot.error}'),
                );
              }

              if (!tripSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final activeTrips = tripSnapshot.data!.docs;
              final hasActiveTrip = activeTrips.isNotEmpty;
              final activeTripId = hasActiveTrip ? activeTrips.first.id : null;
              _syncTracking(activeTripId);

              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Welcome, $name!',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 25),

                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.route, color: Colors.green),
                      title: const Text('Assigned Route'),
                      subtitle: Text(routeId),
                    ),
                  ),

                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.directions_bus,
                        color: Colors.green,
                      ),
                      title: const Text('Bus'),
                      subtitle: Text(busNumber),
                    ),
                  ),

                  const SizedBox(height: 25),

                  Card(
                    child: ListTile(
                      leading: Icon(
                        hasActiveTrip ? Icons.check_circle : Icons.pause_circle,
                        color: hasActiveTrip ? Colors.green : Colors.orange,
                      ),
                      title: const Text('Trip Status'),
                      subtitle: Text(
                        hasActiveTrip ? 'Trip Active' : 'Trip Not Started',
                      ),
                    ),
                  ),

                  const SizedBox(height: 25),

                  SizedBox(
                    height: 55,
                    child: ElevatedButton.icon(
                      onPressed: isSaving
                          ? null
                          : hasActiveTrip
                          ? () => endTrip(activeTripId!)
                          : () => startTrip(busNumber, routeId),
                      icon: Icon(hasActiveTrip ? Icons.stop : Icons.play_arrow),
                      label: Text(
                        isSaving
                            ? 'Saving...'
                            : hasActiveTrip
                            ? 'End Trip'
                            : 'Start Trip',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: hasActiveTrip
                            ? Colors.red
                            : Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  OutlinedButton.icon(
                    onPressed: isGettingLocation ? null : getCurrentLocation,
                    icon: const Icon(Icons.my_location),
                    label: Text(
                      isGettingLocation
                          ? 'Getting GPS location...'
                          : 'Get Current Location',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (currentPosition != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'GPS Test Result',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text('Latitude: ${currentPosition!.latitude}'),
                            Text('Longitude: ${currentPosition!.longitude}'),
                            Text(
                              'Accuracy: ${currentPosition!.accuracy.toStringAsFixed(1)} metres',
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 20),
                  const Text(
                    'Live Bus Map',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (routeId == 'kandy-digana')
                    if (activeTripId != null)
                      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('trips')
                            .doc(activeTripId)
                            .snapshots(),
                        builder: (context, locationSnapshot) {
                          final location = locationSnapshot.data?.data();
                          final lat = location?['latitude'];
                          final lon = location?['longitude'];
                          final LatLng? busPoint =
                              lat is num &&
                                  lon is num &&
                                  lat >= -90 &&
                                  lat <= 90 &&
                                  lon >= -180 &&
                                  lon <= 180
                              ? LatLng(lat.toDouble(), lon.toDouble())
                              : null;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              KandyDiganaRouteMap(busPoint: busPoint),
                              const SizedBox(height: 6),
                              if (locationSnapshot.hasError)
                                const Text('Unable to read live bus location.'),
                              if (busPoint == null &&
                                  !locationSnapshot.hasError)
                                const Text(
                                  'Waiting for first GPS upload. The route is still visible.',
                                ),
                              Text('Bus: $busNumber Â· Route: Kandyâ€“Digana'),
                            ],
                          );
                        },
                      )
                    else
                      const KandyDiganaRouteMap()
                  else
                    const Text('No saved map route for this assigned route.'),
                  const SizedBox(height: 6),
                  const Text('Â© OpenStreetMap contributors'),
                  const SizedBox(height: 12),
                  Text(_gpsStatus, style: const TextStyle(color: Colors.grey)),
                  const SizedBox(height: 8),
                  const Text(
                    'GPS sharing continues while this dashboard remains active, '
                    'subject to Android background restrictions.',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

// Kandyâ€“Digana road geometry is bundled as a GeoJSON geometry asset.
// GeoJSON coordinates are [longitude, latitude]; Flutter LatLng uses
// (latitude, longitude).
class KandyDiganaRouteMap extends StatefulWidget {
  final LatLng? busPoint;

  const KandyDiganaRouteMap({super.key, this.busPoint});

  @override
  State<KandyDiganaRouteMap> createState() => _KandyDiganaRouteMapState();
}

class _KandyDiganaRouteMapState extends State<KandyDiganaRouteMap> {
  late final Future<List<LatLng>> _routePoints = _loadRoutePoints();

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
          return Text('Could not load Kandyâ€“Digana route: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 280,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final route = snapshot.data!;
        final markers = <Marker>[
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
              child: const Icon(
                Icons.directions_bus,
                color: Colors.green,
                size: 42,
              ),
            ),
        ];
        return SizedBox(
          height: 320,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: FlutterMap(
              options: MapOptions(
                initialCameraFit: CameraFit.coordinates(
                  coordinates: route,
                  padding: const EdgeInsets.all(28),
                ),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.bus_eka',
                ),
                PolylineLayer(
                  polylines: [
                    Polyline(points: route, color: Colors.blue, strokeWidth: 5),
                  ],
                ),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
        );
      },
    );
  }
}
