import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'firebase_options.dart';
import 'conductor_login_page.dart';
import 'passenger_home_page.dart';
import 'route_map.dart';
import 'app_theme.dart';
import 'ui_components.dart';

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
      theme: buildAppTheme(),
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
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(
                      Icons.directions_bus,
                      size: 72,
                      color: Colors.green,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const PageHeading(
                    title: 'Welcome to Bus Eka',
                    subtitle: 'Your bus, a little closer. Choose how you want to travel today.',
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(
                            Icons.person_outline,
                            size: 36,
                            color: Colors.green,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Find your next bus',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Search your destination, follow a live bus and see when it might arrive.',
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.search),
                            label: const Text('Passenger'),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const PassengerHomePage(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            size: 36,
                            color: Colors.green,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Share your bus journey',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Approved conductors can start a trip and share their bus location.',
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.login),
                            label: const Text('Conductor'),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ConductorLoginPage(),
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
          ),
        ),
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
                  PageHeading(
                    title: 'Welcome, $name!',
                    subtitle: hasActiveTrip
                        ? 'Your trip is active. Keep location sharing on so passengers can find your bus.'
                        : 'Ready for the road? Start your assigned trip to share your bus location.',
                  ),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.route, color: Colors.green),
                      title: const Text('Assigned Route'),
                      subtitle: Text(
                        routeId == 'kandy-digana' ? 'Kandy - Digana' : routeId,
                      ),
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
                    width: double.infinity,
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
                      child: ExpansionTile(
                        leading: const Icon(
                          Icons.gps_fixed,
                          color: Colors.green,
                        ),
                        title: const Text('Location details'),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          20,
                          0,
                          20,
                          20,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Latitude: ${currentPosition!.latitude}'),
                          Text('Longitude: ${currentPosition!.longitude}'),
                          Text(
                            'Accuracy: ${currentPosition!.accuracy.toStringAsFixed(1)} metres',
                          ),
                        ],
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
                              Text('Bus: $busNumber | Route: Kandy - Digana'),
                            ],
                          );
                        },
                      )
                    else
                      const KandyDiganaRouteMap()
                  else
                    const Text('No saved map route for this assigned route.'),
                  const SizedBox(height: 6),
                  const Text('© OpenStreetMap contributors'),
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.location_on_outlined,
                        color: Colors.green,
                      ),
                      title: const Text('Location sharing'),
                      subtitle: Text(_gpsStatus),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Keep this dashboard open during your trip. Location sharing depends on your phone permissions and battery settings.',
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
