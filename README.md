# Vela Maps for OpenHarmony

A port of [Vela Maps](https://github.com/PimpinPumpkin/Vela), PimpinPumpkin's open-source Android maps app, to OpenHarmony and Oniro. It is the port of Vela's "Use Vela without Google" mode, always on: open data and open services only, and nothing reaches Google. It is written in ArkTS with ArkUI (state management V2), builds against API 23, and draws the map with [MapLibre Native](https://github.com/maplibre/maplibre-native) through its OpenHarmony binding.

| Android original | This port |
|---|---|
| <img src="screenshots/android-original.jpg" width="270" alt="Vela Maps on Android, Davis"> | <img src="screenshots/port.jpg" width="270" alt="The port on an OpenHarmony phone, Davis"> |

<img src="screenshots/coffee.jpg" width="200" alt="The Coffee chip: cafes in view"> <img src="screenshots/results.jpg" width="200" alt="Search results"> <img src="screenshots/place.jpg" width="200" alt="A place"> <img src="screenshots/directions.jpg" width="200" alt="Directions with an alternate route">

<img src="screenshots/steps.jpg" width="200" alt="The steps of a route"> <img src="screenshots/layers.jpg" width="200" alt="Map looks"> <img src="screenshots/settings.jpg" width="200" alt="Settings"> <img src="screenshots/dark.jpg" width="200" alt="Dark mode">

## What it does

The port follows Vela at commit `8572525f`:

- **The map** in Vela's look: its Modern palette in light and dark, its map font, OpenFreeMap's vector tiles. Also OpenFreeMap's Bright, Positron, Fiord and Black looks. Pan, zoom and rotate; a scale bar in miles or kilometres; the © OpenStreetMap credit.
- **Search** with [Photon](https://photon.komoot.io) suggestions as you type, biased to the map's area. Results are a list and pins on the map. Home, Work, saved places and recent searches show before you type.
- **Category chips** (Restaurants, Coffee, Gas, Groceries, Things to do, Hotels, Bars, Pharmacy, Parking, Parks). They find the places of that kind in view from the basemap's own tiles, without a request.
- **A place panel**: name, kind, address, coordinates, Save, Share, Set as home or work, and Directions. A long press on the map drops a pin, named after its street and number from [Nominatim](https://nominatim.openstreetmap.org).
- **Directions** by car, on foot and by bike from the FOSSGIS OSRM servers. The panel shows the time for each mode, the alternate routes (the selected one blue on the map, the others grey), and steps worded as Vela words them. A route can be shared as text. With Avoid tolls, highways or ferries, or with bike routes preferring bike lanes, the route comes from the FOSSGIS Valhalla server instead.
- **Saved places, Home and Work, and recent searches**, kept across restarts.
- **Settings**: theme (system, light, dark, with the map following the app), distance units, map look, 3D buildings, keep north up, where the map opens, the route options, the category row, and Clear search history. About has the licence and the credits.

Every request sends an honest User-Agent naming the app, as Vela does. The app's logs never carry a coordinate, a typed text or a place name.

## What differs from the original

Left out of this port:

- everything that asks Google: Google search and suggestions, place details, reviews, photos, popular times, Street View, traffic and Google's routes;
- turn-by-turn navigation, its voice and driving mode, and Android Auto;
- public transit (departure boards and transit routes);
- Vela's own place data (Overture places in PMTiles) and the place icons on the map; places come from Photon and the basemap;
- offline regions and the offline router;
- voice search, named lists with import and export, routes with stops, Depart at and Arrive by, toll prices, alerts, GPX tracks, links from other apps, shortcuts;
- the satellite, terrain, transit and traffic layers;
- the translations: the port is in English.

Known rough edges:

- the last visible row of the Steps panel is cut off at the panel's edge, and the first step shows a circle where Vela shows a depart arrow;
- there is no tilt gesture, so the map stays flat and the 3D buildings setting shows nothing;
- the Drive, Walk and Bike tabs have no accessibility labels, and the Bike tab shows a pin glyph;
- the camera does not fit the whole route above the Directions panel;
- the destination pin is a plain dot on the map while the card shows a red pin;
- going back from Directions loses the results list;
- sharing a route puts its text in the title only, so some apps receive no text;
- nothing has been tried with a location fix: the locate button, the location dot and "Your location" as a start are untested.

## Build and install

You need the OpenHarmony SDK (API 23), the OpenHarmony command-line tools, and the [`oniro-app`](https://www.npmjs.com/package/@oniroproject/oniro-app) CLI. The device needs network.

```sh
oniro-app build          # installs the ohpm packages, then builds a signed HAP under entry/build/default/outputs/default/
oniro-app app install    # installs it on the connected device or emulator
oniro-app app launch
```

The map engine comes from ohpm: [`@maplibre/native-ffi`](https://github.com/maplibre/maplibre-native-ffi) and its OpenGL ES backend `@maplibre/native-ffi-opengl`, 0.202611.0. Their native libraries are built for arm64 and x86_64. The app has no native code of its own.

`signatures/` holds development signing material made from the OpenHarmony SDK's public development key (`toolchains/lib/OpenHarmony.p12`), so a clone builds a signed HAP as it is. It is for development only; sign a release with your own keys (`oniro-app sign`).

The unit tests (the route, search and address parsers, the units and times, the stores) are under `entry/src/ohosTest`.

## How it was made

The map came first, written before any of the app: `entry/src/main/ets/map/`. It has the engine's lifecycle and gestures from maplibre-native-ffi's ArkUI example, Vela's palettes and looks, and `VelaMap.shared()`, the one API the screens use for the camera, pins, route lines and taps. Each part was tried on a phone first.

The app around it was produced by an automated app factory. The factory read Vela's source and a brief of what to port, wrote a specification (`.factory/appspec.json`), and had coding agents implement it: one work item for the map engine, one for the data layer, and one per screen. It then checked the result on a phone with 17 acceptance flows against live services. Four review notes went back to it as feedback: on the dark-mode panels, and on the home screen's controls showing under them. The commit history is the factory's own, one commit per work item and iteration.

## Licence and credits

Vela Maps is by [PimpinPumpkin](https://github.com/PimpinPumpkin) and its contributors, licensed under the GNU General Public License v3.0. This port is a derivative work under the same licence; see [LICENSE](LICENSE). The launcher icon is Vela's, and the map font is loaded from Vela's font host.

The map controller and gestures in `entry/src/main/ets/map/` (`MapController.ets`, `gestures.ets`) come from [maplibre-native-ffi](https://github.com/maplibre/maplibre-native-ffi)'s ArkUI example, BSD-2-Clause.

Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors. Tiles by [OpenFreeMap](https://openfreemap.org). Search by Photon (Komoot), addresses by Nominatim, and routes by the FOSSGIS servers ([OSRM](https://routing.openstreetmap.de), [Valhalla](https://valhalla1.openstreetmap.de)).
