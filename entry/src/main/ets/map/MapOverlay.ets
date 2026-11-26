// The sources and layers VelaMap draws over the basemap: routes, the navigation line, the dot, the pins.

import { MapHandle } from '@maplibre/native-ffi';
import { hx } from './MapStyle';

type Json = Record<string, Object>;

export const ROUTES = 'vela-routes';
export const ME = 'vela-me';
export const PINS = 'vela-pins';
export const NAV = 'vela-nav';
export const DOT_BLUE = 0x4285f4;
export const DOT_GREY = 0x9aa0a6;
const STOP_RED = 0xea4335;
const START_TEAL = 0x14857a;

/** A layer from its JSON text: the engine takes objects, and style keys are not identifiers. */
function layer(text: string): Json {
  return JSON.parse(text) as Json;
}

/** Adds the overlay sources and layers below the first symbol layer (`before`). */
export function addOverlayLayers(map: MapHandle, night: boolean, before: string | undefined): void {
  map.discarding.addGeoJsonSource(ROUTES, { maxZoom: 18 });
  map.discarding.addGeoJsonSource(ME, {});
  map.discarding.addGeoJsonSource(PINS, { maxZoom: 18 });
  map.discarding.addGeoJsonSource(NAV, { maxZoom: 18 });
  const routeJoin = '"layout": { "line-join": "round", "line-cap": "round" }';
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-route-alt-casing", "type": "line", "source": "${ROUTES}",
      "filter": ["==", ["get", "selected"], false], ${routeJoin},
      "paint": { "line-color": "${night ? hx(0x4a515c) : hx(0x7d848c)}", "line-width": ["interpolate", ["linear"], ["zoom"], 8, 6, 16, 12] } }`), before);
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-route-alt", "type": "line", "source": "${ROUTES}",
      "filter": ["==", ["get", "selected"], false], ${routeJoin},
      "paint": { "line-color": "${night ? hx(0x6b7380) : hx(0x9aa0a6)}", "line-width": ["interpolate", ["linear"], ["zoom"], 8, 4, 16, 9] } }`), before);
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-route-casing", "type": "line", "source": "${ROUTES}",
      "filter": ["==", ["get", "selected"], true], ${routeJoin},
      "paint": { "line-color": "${night ? hx(0x0b3d91) : hx(0x1557b0)}", "line-width": ["interpolate", ["linear"], ["zoom"], 8, 7, 16, 14] } }`), before);
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-route", "type": "line", "source": "${ROUTES}",
      "filter": ["==", ["get", "selected"], true], ${routeJoin},
      "paint": { "line-color": "${hx(0x1f6feb)}", "line-width": ["interpolate", ["linear"], ["zoom"], 8, 5, 16, 10] } }`), before);
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-nav-casing", "type": "line", "source": "${NAV}", ${routeJoin},
      "paint": { "line-color": ["match", ["get", "part"], "done", "${hx(0x7d848c)}", "${night ? hx(0x0b3d91) : hx(0x1557b0)}"],
        "line-width": ["interpolate", ["linear"], ["zoom"], 8, 7, 16, 16] } }`), before);
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-nav-line", "type": "line", "source": "${NAV}", ${routeJoin},
      "paint": { "line-color": ["match", ["get", "part"], "done", "${hx(DOT_GREY)}", "${hx(0x1f6feb)}"],
        "line-width": ["interpolate", ["linear"], ["zoom"], 8, 5, 16, 11] } }`), before);
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-me-accuracy", "type": "circle", "source": "${ME}",
      "paint": { "circle-color": ["case", ["get", "stale"], "${hx(DOT_GREY)}", "${hx(DOT_BLUE)}"], "circle-opacity": 0.15,
        "circle-stroke-color": ["case", ["get", "stale"], "${hx(DOT_GREY)}", "${hx(DOT_BLUE)}"],
        "circle-stroke-opacity": 0.3, "circle-stroke-width": 1, "circle-pitch-alignment": "map",
        "circle-radius": ["interpolate", ["exponential", 2], ["zoom"], 0, 0, 22,
          ["/", ["*", ["get", "accuracy"], 2147483648], ["*", 40075016.686, ["get", "cosLat"]]]] } }`));
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-me", "type": "circle", "source": "${ME}",
      "paint": { "circle-color": ["case", ["get", "stale"], "${hx(DOT_GREY)}", "${hx(DOT_BLUE)}"], "circle-radius": 7,
        "circle-stroke-color": "${hx(0xffffff)}", "circle-stroke-width": 2.5 } }`));
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-pins", "type": "circle", "source": "${PINS}",
      "filter": ["!", ["in", ["get", "kind"], ["literal", ["start", "stop"]]]],
      "paint": {
        "circle-color": ["match", ["get", "kind"], "start", "${hx(0x1e8e3e)}", "stop", "${hx(0xf2a65a)}", "saved", "${hx(0x14857a)}", "${hx(0xea4335)}"],
        "circle-radius": ["case", ["any", ["get", "selected"], ["==", ["get", "kind"], "place"]], 11, 7],
        "circle-stroke-color": "${hx(0xffffff)}", "circle-stroke-width": 2 } }`));
  // The destination: a red pin of stacked circles, its tip on the point (the head 18 px above it).
  const stopLayers: number[][] = [[0, 2.5, 0], [-4, 3.5, 0], [-8, 5, 0], [-13, 7.5, 2], [-18, 9, 2]];
  stopLayers.forEach((s: number[], i: number) => {
    map.discarding.addStyleLayerJson(layer(`{ "id": "vela-pins-stop-${i}", "type": "circle", "source": "${PINS}",
        "filter": ["==", ["get", "kind"], "stop"],
        "paint": { "circle-color": "${hx(STOP_RED)}", "circle-radius": ${s[1]}, "circle-translate": [0, ${s[0]}],
          "circle-translate-anchor": "viewport", "circle-pitch-alignment": "viewport",
          "circle-stroke-color": "${hx(0xffffff)}", "circle-stroke-width": ${i === 4 ? 2 : 0} } }`));
  });
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-pins-stop-centre", "type": "circle", "source": "${PINS}",
      "filter": ["==", ["get", "kind"], "stop"],
      "paint": { "circle-color": "${hx(0xffffff)}", "circle-radius": 3.5, "circle-translate": [0, -18],
        "circle-translate-anchor": "viewport", "circle-pitch-alignment": "viewport" } }`));
  // The start: a hollow teal circle.
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-pins-start", "type": "circle", "source": "${PINS}",
      "filter": ["==", ["get", "kind"], "start"],
      "paint": { "circle-color": "${hx(0xffffff)}", "circle-radius": 6, "circle-stroke-color": "${hx(START_TEAL)}",
        "circle-stroke-width": 4, "circle-pitch-alignment": "viewport" } }`));
  map.discarding.addStyleLayerJson(layer(`{ "id": "vela-pins-label", "type": "symbol", "source": "${PINS}",
      "layout": { "text-field": ["get", "title"], "text-font": ["Noto Sans Bold"], "text-size": 12,
        "text-anchor": "top", "text-offset": [0, 1.1], "text-max-width": 9, "text-optional": true,
        "symbol-sort-key": ["case", ["get", "selected"], 0, 1] },
      "paint": { "text-color": "${night ? hx(0xe8eaed) : hx(0x3c4043)}", "text-halo-color": "${night ? hx(0x11161c) : hx(0xffffff)}",
        "text-halo-width": 1.5 } }`));
}
