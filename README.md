# bus_eka

Flutter bus tracking pilot for the Kandy–Digana route.

## Material 3 interface

The app uses Flutter's built-in Material 3 widgets with the existing green seed,
green app bars and actions, white backgrounds, orange waiting state, red errors
and blue route line. No UI dependencies or image assets were added.

| Step | Interface | Status |
| --- | --- | --- |
| 115 | Common app theme | Implemented |
| 116 | Welcome and role selection | Implemented |
| 117 | Passenger home screen | Implemented |
| 118 | Destination search | Implemented for Kandy and Digana |
| 119 | Live bus details | Implemented with GPS-based estimates |
| 120 | Conductor login | Updated; authentication and approval checks preserved |
| 121 | Conductor dashboard | Updated; trip and GPS operations preserved |
| 122 | UI testing | Automated layout and interaction coverage added |

Passenger navigation has Search and Waiting tabs. A fixed, full-width waiting
button is enabled after a valid pickup and destination are selected. The larger
interactive map includes zoom and route-fit controls. Waiting status remains
local to the phone. The login screen supports password visibility and autofill.

Run `flutter analyze` and `flutter test`. The 15 automated tests cover arrival
matching, role selection, destination search visibility, navigation, login
controls, and layouts at 320 × 568 with text enlarged to 200%. Live Firebase
sign-in, map tiles and background GPS still need a connected-device smoke test.

## Passenger journey matching and arrivals

- Type Kandy or Digana as the destination, or select a matching search
  suggestion. The route, pickup controls and arrivals stay hidden until a
  supported destination is entered. Clearing the search or entering an
  unsupported place hides them again and clears the previous pickup.
- Tap the blue route to select a pickup, or use a terminal pickup chip.
  Map selections must be within 300 metres of the saved road and are snapped
  to that road. Pickup and destination must be at least 100 metres apart.
- All eligible public buses are listed, ordered by estimated arrival at pickup.
  The map shows the first listed bus. Buses with an unconfirmed direction are
  labelled with an ETA pending state.
- Direction and speed are inferred from two successive GPS publications, at
  least five seconds apart and with at least 20 metres of road movement.
  Buses travelling in the opposite direction or more than 100 metres beyond
  pickup are excluded. Locations older than 60 seconds, in the future, or
  more than 300 metres from the route are excluded.
- ETA is remaining road distance divided by observed speed (1–33.33 m/s).
  It refreshes with GPS updates; traffic, stops and future speed are not predicted.
  Stationary buses and unreliable movement show ETA pending. A new passenger
  session needs successive GPS updates before estimates become available.
- Destinations are limited to the two pilot terminals because the project has
  no verified intermediate stop catalogue. Waiting status stays on this phone.

This uses the existing `public_buses` fields and Firestore rules; no backend
schema changes or deployment are required.

Validation: `flutter analyze` and `flutter test`.

The saved geometry ends at the Digana main-road bus stop (approximately
7.29918 N, 80.73469 E), rather than continuing east towards Teldeniya.
Endpoint reference: [Digana Bus Stop](https://lk.near-place.com/digana-bus-stop-kandy-mahiyangane-padiyatalawa-highway-digana).

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
