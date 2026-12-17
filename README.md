# Vela Maps for OpenHarmony

A port of [Vela Maps](https://github.com/PimpinPumpkin/Vela), PimpinPumpkin's open-source Android maps app, to OpenHarmony and Oniro. It is the port of Vela's "Use Vela without Google" mode, always on: open data and open services only, and nothing reaches Google. It is written in ArkTS with ArkUI (state management V2), builds against API 23, and draws the map with [MapLibre Native](https://github.com/maplibre/maplibre-native) through its OpenHarmony binding.

| Android original | This port |
|---|---|
| <img src="screenshots/android-original.jpg" width="270" alt="Vela Maps on Android, Davis"> | <img src="screenshots/port.jpg" width="270" alt="The port on an OpenHarmony phone, Davis"> |

<img src="screenshots/navigation.jpg" width="200" alt="Turn-by-turn navigation"> <img src="screenshots/arrived.jpg" width="200" alt="Arrival"> <img src="screenshots/directions.jpg" width="200" alt="Directions from your location, with Start"> <img src="screenshots/tilt.jpg" width="200" alt="The map tilted, with 3D buildings">

<img src="screenshots/coffee.jpg" width="200" alt="The Coffee chip: cafes in view"> <img src="screenshots/results.jpg" width="200" alt="Search results"> <img src="screenshots/place.jpg" width="200" alt="A place"> <img src="screenshots/steps.jpg" width="200" alt="The steps of a route">

<img src="screenshots/layers.jpg" width="200" alt="Map looks"> <img src="screenshots/settings.jpg" width="200" alt="Settings"> <img src="screenshots/dark.jpg" width="200" alt="Dark mode">

## What it does

The port follows Vela at commit `8572525f`:

- **The map** in Vela's look: its Modern palette in light and dark, its map font, OpenFreeMap's vector tiles. Also OpenFreeMap's Bright, Positron, Fiord and Black looks. Pan, zoom, rotate, and tilt with a two-finger drag, which raises the buildings in 3D at close zoom; a scale bar in miles or kilometres; the © OpenStreetMap credit.
- **Search** with [Photon](https://photon.komoot.io) suggestions as you type, biased to the map's area. Results are a list and pins on the map. Home, Work, saved places and recent searches show before you type.
- **Category chips** (Restaurants, Coffee, Gas, Groceries, Things to do, Hotels, Bars, Pharmacy, Parking, Parks). They find the places of that kind in view from the basemap's own tiles, without a request.
- **A place panel**: name, kind, address, coordinates, Save, Share, Set as home or work, and Directions. A long press on the map drops a pin, named after its street and number from [Nominatim](https://nominatim.openstreetmap.org).
- **Directions** by car, on foot and by bike from the FOSSGIS OSRM servers. The panel shows the time for each mode, the alternate routes (the selected one blue on the map, the others grey), and steps worded as Vela words them. A route can be shared as text. With Avoid tolls, highways or ferries, or with bike routes preferring bike lanes, the route comes from the FOSSGIS Valhalla server instead.
- **Turn-by-turn navigation**, started with Start in Directions.
  - **The screen:** Vela's green turn banner with the distance and the instruction in Vela's words, and a "Then" tab when the next turn comes soon. The bottom bar shows the remaining time, the distance and the arrival time, with End and the list of steps still ahead. Buttons switch heading-up and north-up, show an overview of the rest of the route, and mute the turn alerts. Also: Re-center after a pan, the speed, the name of the road being driven, and an arrival card.
  - **The camera:** it follows the car tilted and heading-up, zooming out with speed, and the part of the route already driven turns grey.
  - **The engine:** a port of Vela's. It snaps each fix to the route, advances the steps and computes the arrival time. It detects leaving the route and reroutes through the same router.
  - **Alerts:** a chime and a vibration before each turn, in place of Vela's voice.
- **Location**: the blue dot with its accuracy halo, the locate button, and "Your location" as the start of a route. Permission is asked on first use, never at launch.
- **Saved places, Home and Work, and recent searches**, kept across restarts.
- **Settings**: theme (system, light, dark, with the map following the app), distance units, map look, 3D buildings, keep north up, where the map opens, the route options, the category row, and Clear search history.
  - Navigation: keep the screen on, ask before ending, vibrate on turns, show speed.
  - Diagnostics: Vela's two demo modes. "Simulate driving" drives a route without GPS, at 1×, 4× or 10×; "Simulate my location" puts you at the map's center.
  - About has the licence and the credits.

Every request sends an honest User-Agent naming the app, as Vela does. The app's logs never carry a coordinate, a typed text or a place name.

## What differs from the original

Left out of this port:

- everything that asks Google: Google search and suggestions, place details, reviews, photos, popular times, Street View, traffic and Google's routes;
- spoken guidance: OpenHarmony's public SDK has no text-to-speech, so a chime and a vibration announce each turn instead;
- in navigation: lane guidance, speed limits and cameras (Vela's own data), traffic and faster-route offers, and navigation in the background, on the lock screen or in a notification (the drive runs while the app is on screen, with the screen kept on); Android Auto;
- public transit (departure boards and transit routes);
- Vela's own place data (Overture places in PMTiles) and the place icons on the map; places come from Photon and the basemap;
- offline regions and the offline router;
- voice search, named lists with import and export, routes with stops, Depart at and Arrive by, toll prices, alerts, GPX tracks, links from other apps, shortcuts;
- the satellite, terrain, transit and traffic layers;
- the translations: the port is in English.

Known rough edges:

- navigation has been driven only by the demo mode on a phone indoors. Real GPS fixes, and leaving the route with a reroute (which the demo never does, as in Vela), are covered by unit tests only;
- in Settings, the rows that have a hint sit close to each other.

## Build and install

You need the OpenHarmony SDK (API 23), the OpenHarmony command-line tools, and the [`oniro-app`](https://www.npmjs.com/package/@oniroproject/oniro-app) CLI. The device needs network.

```sh
oniro-app sign           # writes development signing configs (from the SDK's public development key) into build-profile.json5
oniro-app build          # installs the ohpm packages, then builds a signed HAP under entry/build/default/outputs/default/
oniro-app app install    # installs it on the connected device or emulator
oniro-app app launch
```

The map engine comes from ohpm: [`@maplibre/native-ffi`](https://github.com/maplibre/maplibre-native-ffi) and its OpenGL ES backend `@maplibre/native-ffi-opengl`, 0.202611.0. Their native libraries are built for arm64 and x86_64. The app has no native code of its own.

The repository holds no signing material: `oniro-app sign` makes it under `signatures/`, which is git-ignored, and adds the `signingConfigs` to `build-profile.json5` (leave that change out of commits).

The unit tests are under `entry/src/ohosTest`. They cover the route, search and address parsers, the units and times, the stores, the navigation engine (progress, steps, leaving the route, arrival, the arrival time), the demo drive's pace, the alerts and the tilt gesture.

## Releasing

Releases go to the [Oniro App Store](https://store.iparo.app) from GitHub Actions ([`.github/workflows/oniro-store.yml`](.github/workflows/oniro-store.yml)). The shared [`oniro-app-store-actions`](https://github.com/eclipse-oniro4openharmony/oniro-app-store-actions) workflow builds the app from the tagged commit with the public OpenHarmony SDK, attaches it to a GitHub release and registers it with the store, which marks it *Built from source*. No secrets are stored in the repository.

1. Raise `versionCode` (and `versionName`) in `AppScope/app.json5`; the store accepts only a higher `versionCode` than the last published one.
2. Commit and push to `main`.
3. Tag and push: `git tag v1.0.1 && git push origin v1.0.1`.

CI signs with the SDK's development key. The first release creates the store listing, owned by the GitHub account that pushed the tag, which must have signed in to the store once. The bundle name is `com.oniro.factory.vela`.

## How it was made

The map came first, written before any of the app: `entry/src/main/ets/map/`. It has the engine's lifecycle and gestures from maplibre-native-ffi's ArkUI example, Vela's palettes and looks, and `VelaMap.shared()`, the one API the screens use for the camera, pins, route lines and taps. Each part was tried on a phone first.

The app around it was produced by an automated app factory. The factory read Vela's source and a brief of what to port, wrote a specification (`.factory/appspec.json`), and had coding agents implement it: one work item for the map engine, one for the data layer, and one per screen. It then checked the result on a phone with 17 acceptance flows against live services. Four review notes went back to it as feedback: on the dark-mode panels, and on the home screen's controls showing under them.

Navigation came from a second run of the factory, which continued this repository where it was. It worked from Vela's navigation code and a brief that covered:
- the navigation screen and engine;
- location and the demo modes;
- the tilt gesture;
- the rough edges of the first version.

Its 34 acceptance flows ran on a phone, using the demo modes in place of GPS. The tilt and the Steps list were checked on the phone with injected touches and screenshots.

A third run polished what a person saw wrong on the phone:
- the position arrow in navigation, which was drawn at a third of its size and beside the route;
- the Settings hints, which were cut to one line;
- the symbols for Work, for the row menus and for 3D buildings;
- long names in Search, the tiles in Layers, and the location-off alert.

It added six flows whose screenshots a model judged, ran on four emulators, and its result was checked on the phone.

The commit history is the factory's own, one commit per work item and iteration.

## Licence and credits

Vela Maps is by [PimpinPumpkin](https://github.com/PimpinPumpkin) and its contributors, licensed under the GNU General Public License v3.0. This port is a derivative work under the same licence; see [LICENSE](LICENSE). The launcher icon is Vela's, and the map font is loaded from Vela's font host.

The map controller and gestures in `entry/src/main/ets/map/` (`MapController.ets`, `gestures.ets`) come from [maplibre-native-ffi](https://github.com/maplibre/maplibre-native-ffi)'s ArkUI example, BSD-2-Clause.

Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors. Tiles by [OpenFreeMap](https://openfreemap.org). Search by Photon (Komoot), addresses by Nominatim, and routes by the FOSSGIS servers ([OSRM](https://routing.openstreetmap.de), [Valhalla](https://valhalla1.openstreetmap.de)).
