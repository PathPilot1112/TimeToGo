# TimeToGo — Flutter App

Full Flutter (Material 3) port of **TimeToGo**, powered by the OpenSky Network REST API, free aircraft registry & photography lookups, keyless Open-Meteo weather, and OpenStreetMap tiles.

## Included Views
- **Radar** — Live interactive OpenStreetMap radar (`flutter_map`) with distinct aircraft silhouettes & proportional sizes (**A380, 747/A340, wide-body A350/787/777/A330, airliner, military, small GA, helicopter**), real aircraft photography (Planespotters.net + hexdb.io), trajectory polylines, altitude profile (`CustomPainter`), aircraft flight history, and airport arrivals/departures board.
- **Passes** — Local boarding pass wallet (`shared_preferences`), live camera **boarding pass barcode scanner** (`mobile_scanner`, IATA Resolution 792 PDF417/Aztec/QR/DataMatrix + paste fallback), QR display (`qr_flutter`), live destination weather, and express rail transfer widgets.
- **Trains** — Interactive airport express and high-speed rail corridor maps with estimated stop schedules and live destination weather.
- **Spotter** — Overhead aircraft ranked by ground distance, slant range, bearing, and elevation angle above the horizon with live aircraft photos.
- **Offline** — Cached OpenSky snapshots and observed trajectory plots saved locally for airplane mode.

## APIs Used & Keys Required
| Service | Purpose | API Key Needed? |
|---|---|---|
| OpenStreetMap / CARTO Positron | Interactive vector map tiles | **No** (free, keyless) |
| Open-Meteo | Live airport & destination weather | **No** (free, keyless) |
| hexdb.io | Registration, ICAO type code, model & owner by ICAO24 | **No** (free, keyless) |
| Planespotters.net | Real aircraft photo by ICAO24 hex or tail registration | **No** (free, credit photographer) |
| OpenSky Network | Live ADS-B state vectors, tracks & history | Optional (anonymous works; pass `credentials.json` for higher rate limits) |

## Run Locally

```bash
cd flutter_app
flutter pub get

# Pass your downloaded OpenSky credentials JSON directly (never committed into source code)
flutter run -d 8d4d427 --dart-define-from-file="C:\Users\DELL\Downloads\credentials.json"
```

Alternatively, pass them individually with `--dart-define=OPENSKY_CLIENT_ID=... --dart-define=OPENSKY_CLIENT_SECRET=...`. If omitted, TimeToGo falls back to anonymous OpenSky `/states/all` queries.

## Required Permissions

### Android (`android/app/src/main/AndroidManifest.xml`)
Place inside `<manifest>` above `<application>`:

```xml
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.CAMERA" />
```

### iOS (`ios/Runner/Info.plist`)
- `NSLocationWhenInUseUsageDescription` — Center the live radar on your position.
- `NSCameraUsageDescription` — Scan PDF417, Aztec, and QR boarding pass barcodes.

