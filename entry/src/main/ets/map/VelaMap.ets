// VelaMap: the one map of the app, and everything a screen does with it.
//
// There is one map. MapView (MapView.ets) shows it; the home screen holds the MapView, and the
// panels over it (search results, a place, directions) draw on the same map through
// VelaMap.shared(): pins, route lines, the camera. No screen creates a second map.
//
//   const map = VelaMap.shared();
//   map.setLook('vela', dark);                       // the style; dark repaints it at night
//   map.jumpTo({ lat: 38.5449, lng: -121.7405 }, 13); // or flyTo, fitPoints, zoomIn, resetNorth
//   map.setPins([{ id: 'r1', lat, lng, title: 'Name', kind: 'result', selected: false }]);
//   map.setRoutes([{ id: 'route-0', points: [...], selected: true }]);
//   map.setInsets({ top: 0, bottom: 320, left: 0, right: 0 }); // a panel covers the bottom 320 vp
//   map.addListener(listener);                       // taps, long presses, the camera at rest
//
// Every call can be made before the map is ready: VelaMap keeps what it was asked to show and
// shows it once the map and its style are loaded, and again after every style change.
// Coordinates are degrees (WGS84); screen points and insets are vp of the MapView.
//
// The map logs what it draws under the hilog tag "VelaMap" (style loaded, pins, routes, taps),
// for tests: counts and names of kinds, never a coordinate or a place name.

import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  CameraUpdateMode,
  LatLng,
  LogicalSize,
  MapHandle,
  MapProjectionHandle,
  RenderedFeature,
  SourceFeature,
} from '@maplibre/native-ffi';
import {
  GeoPoint, PinKind, MapPin, RouteLine, MapFeature, MapTap, CameraState, Insets, MapListener, CameraTarget, ScreenPoint,
} from './MapTypes';
import { MapController } from './MapController';
import { splitPolyline, SplitLine, UserMoveTracker } from './MapLogic';
import { B3D_TILT_OFF, B3D_TILT_ON, BUILDINGS_3D, hx, isDarkLook, loadStyle, MapLook, styleUrlOf } from './MapStyle';

const TAG = 'VelaMap';
const DOMAIN = 0x0000;

export type {
  GeoPoint, PinKind, MapPin, RouteLine, MapFeature, MapTap, CameraState, Insets, MapListener, CameraTarget, ScreenPoint,
} from './MapTypes';

type Json = Record<string, Object>;

class Geometry {
  type: string = 'Point';
  coordinates: number[] | number[][] = [];
}

class Feature {
  type: string = 'Feature';
  geometry: Geometry = new Geometry();
  properties: Record<string, string | number | boolean> = {};
}

class FeatureCollection {
  type: string = 'FeatureCollection';
  features: Feature[] = [];
}

/** OpenMapTiles' vector source, in every look. */
const BASEMAP = 'openmaptiles';
const PINS = 'vela-pins';
const ROUTES = 'vela-routes';
const ME = 'vela-me';
const NAV = 'vela-nav';
const DOT_BLUE = 0x4285f4;
const DOT_GREY = 0x9aa0a6;
const STOP_RED = 0xea4335;
const START_TEAL = 0x14857a;
/** Half the side of the box a tap looks in, vp. */
const TAP_SLOP = 12;

/** A layer from its JSON text: the engine takes objects, and style keys are not identifiers. */
function layer(text: string): Json {
  return JSON.parse(text) as Json;
}

export class VelaMap {
  private static instance: VelaMap | undefined = undefined;

  static shared(): VelaMap {
    if (VelaMap.instance === undefined) {
      VelaMap.instance = new VelaMap();
    }
    return VelaMap.instance;
  }

  private engine: MapController | undefined = undefined;
  private map: MapHandle | undefined = undefined;
  private styleReady = false;
  private styleGeneration = 0;
  private firstSymbolLayer: string | undefined = undefined;

  private lookNow: MapLook = 'vela';
  private darkNow = false;
  private buildings3dNow = true;
  private pins: MapPin[] = [];
  private routes: RouteLine[] = [];
  private me: GeoPoint | null = null;
  private meAccuracy = 0;
  private meStale = false;
  private meVisible = true;
  private navRoute: GeoPoint[] | null = null;
  private navTravelled = 0;
  private frameTimer = -1;
  private insets: Insets = { top: 0, bottom: 0, left: 0, right: 0 };
  private pendingCamera: CameraState | undefined = { lat: 20, lng: 0, zoom: 1.5, bearing: 0, pitch: 0 };
  private lastCamera: CameraState = { lat: 20, lng: 0, zoom: 1.5, bearing: 0, pitch: 0 };
  private listeners: MapListener[] = [];
  private idleTimer = -1;
  private extruded = false;
  private rotateOn = true;
  private userMove = new UserMoveTracker();

  // ---- The view (MapView calls these) ----

  /** The engine of the MapView on screen, created on first use. */
  engineFor(scaleFactor: number): MapController {
    if (this.engine === undefined) {
      this.engine = new MapController(scaleFactor, {
        onReady: (map: MapHandle) => this.onReady(map),
        onStyleLoaded: () => this.onStyleLoaded(),
        onCameraChanged: () => this.onCameraChanged(),
        onError: (message: string) => hilog.error(DOMAIN, TAG, 'error %{public}s', message),
      });
      this.engine.start();
    }
    return this.engine;
  }

  /** The MapView went away for good: the next one starts a new engine with the same state. */
  releaseEngine(): void {
    const engine = this.engine;
    this.engine = undefined;
    this.map = undefined;
    this.styleReady = false;
    this.pendingCamera = this.lastCamera;
    engine?.dispose();
  }

  // ---- The look ----

  /** The style: a look, and whether the app is dark (the Vela look repaints itself at night). */
  setLook(look: MapLook, dark: boolean): void {
    if (look === this.lookNow && dark === this.darkNow && this.map !== undefined && this.styleGeneration > 0) {
      return;
    }
    this.lookNow = look;
    this.darkNow = dark;
    this.loadStyle();
  }

  get look(): MapLook {
    return this.lookNow;
  }

  /** Whether the map is drawn dark: a dark look, or the Vela look at night. */
  get dark(): boolean {
    return isDarkLook(this.lookNow) || (this.lookNow === 'vela' && this.darkNow);
  }

  /** Extruded buildings when the map is tilted (Vela's "3D buildings", on by default). */
  set3dBuildings(on: boolean): void {
    if (on === this.buildings3dNow) {
      return;
    }
    this.buildings3dNow = on;
    if (this.styleReady) {
      this.map?.discarding.setStyleLayerProperty(BUILDINGS_3D, 'visibility', on ? 'visible' : 'none');
    }
  }

  // ---- The camera ----

  /** The camera as last seen at rest (or as last asked for, before the map is ready). */
  get camera(): CameraState {
    return this.lastCamera;
  }

  /** Moves the camera at once. Keeps the zoom when none is given. */
  jumpTo(center: GeoPoint, zoom?: number): void {
    this.moveCamera(center, zoom, false);
  }

  /** Moves the camera with an animation. Keeps the zoom when none is given. */
  flyTo(center: GeoPoint, zoom?: number): void {
    this.moveCamera(center, zoom, true);
  }

  /** Shows every point, inside the insets, no closer than maxZoom (default 16). */
  fitPoints(points: GeoPoint[], maxZoom?: number): void {
    const map = this.map;
    if (points.length === 0) {
      return;
    }
    if (points.length === 1) {
      this.flyTo(points[0], Math.min(maxZoom ?? 16, 16));
      return;
    }
    if (map === undefined) {
      const c = this.centerOf(points);
      this.pendingCamera = { lat: c.lat, lng: c.lng, zoom: 12, bearing: 0, pitch: 0 };
      return;
    }
    let south = 90;
    let north = -90;
    let west = 180;
    let east = -180;
    for (const p of points) {
      south = Math.min(south, p.lat);
      north = Math.max(north, p.lat);
      west = Math.min(west, p.lng);
      east = Math.max(east, p.lng);
    }
    const pad = 48;
    // Inside the insets: a panel's height is not part of the view the route is fitted to.
    map.discarding.fitCameraToLatLngBounds(
      { southwest: { latitude: south, longitude: west }, northeast: { latitude: north, longitude: east } },
      {
        mode: CameraUpdateMode.ease,
        fit: {
          padding: {
            top: this.insets.top + pad,
            bottom: this.insets.bottom + pad,
            left: this.insets.left + pad,
            right: this.insets.right + pad,
          },
          bearing: 0,
          pitch: 0,
        },
        animation: { durationMs: 600 },
      });
    hilog.info(DOMAIN, TAG, 'camera fit points=%{public}d', points.length);
    const max = maxZoom ?? 16;
    // The fit has no zoom cap of its own: pull back after it when it went closer than max.
    setTimeout(() => {
      if (this.lastCamera.zoom > max) {
        this.moveCamera({ lat: this.lastCamera.lat, lng: this.lastCamera.lng }, max, true);
      }
    }, 700);
  }

  zoomIn(): void {
    this.moveCamera({ lat: this.lastCamera.lat, lng: this.lastCamera.lng }, this.lastCamera.zoom + 1, true);
  }

  zoomOut(): void {
    this.moveCamera({ lat: this.lastCamera.lat, lng: this.lastCamera.lng }, this.lastCamera.zoom - 1, true);
  }

  /** Two-finger rotation on or off (Keep north up); off also turns the map back to north. */
  setRotateEnabled(on: boolean): void {
    this.rotateOn = on;
    if (!on) {
      // Only the bearing: a tilted map stays tilted.
      this.map?.discarding.updateCamera({
        mode: CameraUpdateMode.ease,
        camera: { bearing: 0 },
        animation: { durationMs: 400 },
      });
    }
  }

  /** The follow camera: moves to the target with an animation of durationMs, or at once when it is 0. */
  easeTo(target: CameraTarget, durationMs: number): void {
    const map = this.map;
    const zoom = Math.max(0, Math.min(22, target.zoom));
    const pitch = Math.max(0, Math.min(60, target.pitch));
    if (map === undefined) {
      this.pendingCamera = { lat: target.center.lat, lng: target.center.lng, zoom: zoom, bearing: target.bearing, pitch: pitch };
      this.lastCamera = this.pendingCamera;
      return;
    }
    map.discarding.updateCamera({
      mode: durationMs > 0 ? CameraUpdateMode.ease : CameraUpdateMode.jump,
      camera: {
        center: { latitude: target.center.lat, longitude: target.center.lng },
        zoom: zoom,
        bearing: target.bearing,
        pitch: pitch,
        padding: {
          top: target.padding.top, bottom: target.padding.bottom, left: target.padding.left, right: target.padding.right,
        },
      },
      animation: durationMs > 0 ? { durationMs: durationMs } : undefined,
    });
  }

  /** The camera's tilt now, degrees. */
  pitchNow(): number {
    return (this.readCamera() ?? this.lastCamera).pitch;
  }

  /** MapView's gestures report a gesture's start here. */
  emitGesture(kind: string): void {
    hilog.info(DOMAIN, TAG, 'gesture %{public}s', kind);
    for (const l of this.listeners.slice()) {
      if (l.onUserGesture !== undefined) {
        l.onUserGesture(kind);
      }
    }
  }

  /** Where a coordinate is on the MapView, vp; null before the map is ready. */
  screenPoint(p: GeoPoint): ScreenPoint | null {
    const map = this.map;
    if (map === undefined) {
      return null;
    }
    try {
      const projection = MapProjectionHandle.create(map.getSnapshot().view);
      const s = projection.pixelForLatLng({ latitude: p.lat, longitude: p.lng });
      projection.release();
      return { x: s.x, y: s.y };
    } catch (e) {
      return null;
    }
  }

  /**
   * The route in navigation. While it is set only this line is drawn (setRoutes' lines are kept, hidden);
   * null brings them back.
   */
  setNavRoute(points: GeoPoint[] | null): void {
    this.navRoute = points;
    this.navTravelled = 0;
    this.syncRoutes();
    this.syncNav();
  }

  /** The part of the navigation route already driven, in meters from its start: grey, the rest blue. */
  setNavProgress(travelledM: number): void {
    this.navTravelled = Math.max(0, travelledM);
    this.syncNav();
  }

  get rotateEnabled(): boolean {
    return this.rotateOn;
  }

  /** MapView's gestures call this on every event that moves the camera; listeners hear it once per move. */
  markUserMove(): void {
    if (this.userMove.mark()) {
      hilog.info(DOMAIN, TAG, 'camera move by user');
      for (const l of this.listeners.slice()) {
        if (l.onCameraMoveByUser !== undefined) {
          l.onCameraMoveByUser();
        }
      }
    }
  }

  /** Turns the map back to north up and flat (the compass). */
  resetNorth(): void {
    this.map?.discarding.updateCamera({
      mode: CameraUpdateMode.ease,
      camera: { bearing: 0, pitch: 0 },
      animation: { durationMs: 400 },
    });
  }

  /**
   * The parts of the map that panels cover, in vp. Fits and moves keep what they show in the
   * rest; a place the camera moves to is centered in the part that is not covered.
   */
  setInsets(insets: Insets): void {
    this.insets = insets;
  }

  /** Meters on the ground per vp at the center of the view (for a scale bar). */
  metersPerVp(): number {
    const c = this.lastCamera;
    return 40075016.686 * Math.cos(c.lat * Math.PI / 180) / (512 * Math.pow(2, c.zoom));
  }

  // ---- What is drawn on the map ----

  /** Replaces the pins. */
  setPins(pins: MapPin[]): void {
    this.pins = pins;
    this.syncPins();
  }

  /** Replaces the route lines: the selected one blue on top, the others grey. */
  setRoutes(routes: RouteLine[]): void {
    this.routes = routes;
    this.syncRoutes();
  }

  /** The blue dot where the user is, or none; accuracy in meters (0 when unknown). */
  setUserLocation(point: GeoPoint | null, accuracyMeters: number, stale: boolean = false): void {
    this.me = point;
    this.meAccuracy = accuracyMeters;
    this.meStale = stale;
    this.syncMe();
  }

  /** Shows or hides the dot (navigation draws its own arrow). */
  setUserDotVisible(on: boolean): void {
    this.meVisible = on;
    this.syncMe();
  }

  // ---- Places the map draws ----

  /**
   * The named places of the basemap in view whose class is one of `classes`, nearest the center first, at most
   * `limit`. The classes are OpenMapTiles' poi classes: 'restaurant', 'fast_food', 'cafe', 'bar', 'fuel',
   * 'grocery', 'lodging', 'pharmacy', 'hospital', 'bank', 'post', 'parking', 'park', 'campsite', 'attraction',
   * 'museum', 'cinema', 'theatre', 'zoo' and others. They come from the map's own tiles, with no request; tiles
   * carry them from zoom 14, so a wider view finds few or none (zoom in first). Resolves [] before the map is
   * ready; never rejects.
   */
  async placesInView(classes: string[], limit: number = 30): Promise<MapFeature[]> {
    const map = this.map;
    const session = this.engine?.currentSession;
    const size = this.engine?.currentSize;
    if (map === undefined || session === undefined || size === undefined || classes.length === 0) {
      return [];
    }
    let found: readonly SourceFeature[] = [];
    try {
      found = await session.querySourceFeatures(BASEMAP, {
        sourceLayerIds: ['poi'],
        filter: JSON.parse(`["all", ["has", "name"], ["in", ["get", "class"], ["literal", ${JSON.stringify(classes)}]]]`) as Object,
      });
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'places query failed %{public}s', (e as Error).message);
      return [];
    }
    // The view's box, from its four corners (the map may be turned).
    const corners: GeoPoint[] = [];
    const w: number = size.width ?? 0;
    const h: number = size.height ?? 0;
    const xs: number[] = [0, w, 0, w];
    const ys: number[] = [0, 0, h, h];
    for (let i = 0; i < 4; i++) {
      const c = this.coordinateAt(xs[i], ys[i]);
      if (c !== null) {
        corners.push(c);
      }
    }
    if (corners.length < 4) {
      return [];
    }
    const south = Math.min(...corners.map((c: GeoPoint) => c.lat));
    const north = Math.max(...corners.map((c: GeoPoint) => c.lat));
    const west = Math.min(...corners.map((c: GeoPoint) => c.lng));
    const east = Math.max(...corners.map((c: GeoPoint) => c.lng));
    const center = this.readCamera() ?? this.lastCamera;
    const seen = new Set<string>();
    const places: MapFeature[] = [];
    for (const sf of found) {
      const feature = sf.feature as Json;
      const geometry = feature['geometry'] as Json | undefined;
      if (geometry === undefined || (geometry['type'] as string) !== 'Point') {
        continue;
      }
      const point = this.pointOf(feature);
      if (point.lat < south || point.lat > north || point.lng < west || point.lng > east) {
        continue;
      }
      const props = (feature['properties'] ?? {}) as Json;
      const name = String(props['name:latin'] ?? props['name']);
      const id = String(feature['id'] ?? '');
      // Tiles overlap at their edges: one place can come from two of them.
      const key = id !== '' ? id : `${name}@${point.lat.toFixed(5)},${point.lng.toFixed(5)}`;
      if (seen.has(key)) {
        continue;
      }
      seen.add(key);
      const cls = String(props['class'] ?? '');
      const sub = String(props['subclass'] ?? '');
      places.push({
        source: 'basemap', id: id, name: name,
        category: sub !== '' && sub !== cls ? `${cls}/${sub}` : cls, lat: point.lat, lng: point.lng,
      });
    }
    const d = (p: MapFeature) => Math.pow(p.lat - center.lat, 2) +
      Math.pow((p.lng - center.lng) * Math.cos(center.lat * Math.PI / 180), 2);
    places.sort((a: MapFeature, b: MapFeature) => d(a) - d(b));
    const out = places.slice(0, limit);
    hilog.info(DOMAIN, TAG, 'places in view n=%{public}d', out.length);
    return out;
  }

  // ---- Listening ----

  addListener(listener: MapListener): void {
    if (this.listeners.indexOf(listener) < 0) {
      this.listeners.push(listener);
    }
  }

  removeListener(listener: MapListener): void {
    const i = this.listeners.indexOf(listener);
    if (i >= 0) {
      this.listeners.splice(i, 1);
    }
  }

  // ---- Gestures (MapView calls these) ----

  handleTap(x: number, y: number): void {
    const where = this.coordinateAt(x, y);
    const session = this.engine?.currentSession;
    if (where === null) {
      return;
    }
    if (session === undefined) {
      this.emitTap({ lat: where.lat, lng: where.lng, x: x, y: y, feature: null });
      return;
    }
    session.queryRenderedFeatures({
      kind: 'box',
      value: { min: { x: x - TAP_SLOP, y: y - TAP_SLOP }, max: { x: x + TAP_SLOP, y: y + TAP_SLOP } },
    }).then((found: readonly RenderedFeature[]) => {
      const feature = this.pick(found);
      hilog.info(DOMAIN, TAG, 'tap feature=%{public}s', feature === null ? 'none' : feature.source);
      this.emitTap({ lat: where.lat, lng: where.lng, x: x, y: y, feature: feature });
    }).catch((error: Error) => {
      hilog.warn(DOMAIN, TAG, 'tap query failed %{public}s', error.message);
      this.emitTap({ lat: where.lat, lng: where.lng, x: x, y: y, feature: null });
    });
  }

  handleLongPress(x: number, y: number): void {
    const where = this.coordinateAt(x, y);
    if (where === null) {
      return;
    }
    hilog.info(DOMAIN, TAG, 'long press');
    const tap: MapTap = { lat: where.lat, lng: where.lng, x: x, y: y, feature: null };
    for (const l of this.listeners.slice()) {
      if (l.onLongPress !== undefined) {
        l.onLongPress(tap);
      }
    }
  }

  /** The map, for MapView's gestures. */
  get handle(): MapHandle | undefined {
    return this.map;
  }

  // ---- Inside ----

  private onReady(map: MapHandle): void {
    this.map = map;
    const camera = this.pendingCamera;
    this.pendingCamera = undefined;
    if (camera !== undefined) {
      map.discarding.updateCamera({
        mode: CameraUpdateMode.jump,
        camera: {
          center: { latitude: camera.lat, longitude: camera.lng },
          zoom: camera.zoom,
          bearing: camera.bearing,
          pitch: camera.pitch,
        },
      });
      this.lastCamera = camera;
    }
    this.loadStyle();
  }

  private loadStyle(): void {
    const map = this.map;
    if (map === undefined) {
      return;
    }
    this.styleGeneration += 1;
    const generation = this.styleGeneration;
    const look = this.lookNow;
    const dark = this.darkNow;
    this.styleReady = false;
    loadStyle(look, dark, this.buildings3dNow).then((style: Json) => {
      if (generation !== this.styleGeneration || this.map !== map) {
        return;
      }
      this.firstSymbolLayer = undefined;
      const layers = style['layers'] as Json[];
      for (const l of layers) {
        if ((l['type'] as string) === 'symbol') {
          this.firstSymbolLayer = l['id'] as string;
          break;
        }
      }
      map.discarding.setStyleJson(style);
    }).catch((error: Error) => {
      if (generation !== this.styleGeneration || this.map !== map) {
        return;
      }
      // The style answers through the engine's own HTTP too; let it try with the plain look.
      hilog.warn(DOMAIN, TAG, 'style fetch failed %{public}s, loading the look as it is', error.message);
      this.firstSymbolLayer = undefined;
      map.discarding.setStyleUrl(styleUrlOf(look));
    });
  }

  private onStyleLoaded(): void {
    const map = this.map;
    if (map === undefined) {
      return;
    }
    this.styleReady = true;
    this.extruded = false;
    this.gateExtrusions();
    this.addOverlayLayers(map);
    this.syncRoutes();
    this.syncNav();
    this.syncMe();
    this.syncPins();
    hilog.info(DOMAIN, TAG, 'style loaded look=%{public}s dark=%{public}s', this.lookNow, String(this.dark));
  }

  private addOverlayLayers(map: MapHandle): void {
    const night = this.dark;
    const before = this.firstSymbolLayer;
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

  private syncPins(): void {
    const map = this.map;
    if (map === undefined || !this.styleReady) {
      return;
    }
    const data = new FeatureCollection();
    for (const pin of this.pins) {
      const f = new Feature();
      f.geometry.coordinates = [pin.lng, pin.lat];
      f.properties = { 'pinId': pin.id, 'title': pin.title, 'kind': pin.kind, 'selected': pin.selected };
      data.features.push(f);
    }
    map.discarding.setGeoJsonSourceData(PINS, data);
    hilog.info(DOMAIN, TAG, 'pins n=%{public}d', this.pins.length);
  }

  private syncRoutes(): void {
    const map = this.map;
    if (map === undefined || !this.styleReady) {
      return;
    }
    const data = new FeatureCollection();
    // The selected route last, so it draws over the alternates where they share a road.
    // While a navigation route is set, only it is drawn: the routes are kept and come back on null.
    const ordered = this.navRoute !== null ? new Array<RouteLine>() : this.routes.filter((r: RouteLine) => !r.selected).concat(this.routes.filter((r: RouteLine) => r.selected));
    for (const route of ordered) {
      if (route.points.length < 2) {
        continue;
      }
      const f = new Feature();
      f.geometry.type = 'LineString';
      f.geometry.coordinates = route.points.map((p: GeoPoint) => [p.lng, p.lat]);
      f.properties = { 'routeId': route.id, 'selected': route.selected };
      data.features.push(f);
    }
    map.discarding.setGeoJsonSourceData(ROUTES, data);
    const selected = this.routes.find((r: RouteLine) => r.selected);
    hilog.info(DOMAIN, TAG, 'routes n=%{public}d selected=%{public}s', this.routes.length,
      selected === undefined ? 'none' : selected.id);
  }

  private syncNav(): void {
    const map = this.map;
    if (map === undefined || !this.styleReady) {
      return;
    }
    const data = new FeatureCollection();
    const route = this.navRoute;
    if (route !== null && route.length >= 2) {
      const split: SplitLine = splitPolyline(route, this.navTravelled);
      const parts: GeoPoint[][] = [];
      const names: string[] = ['done', 'ahead'];
      parts.push(split.done);
      parts.push(split.ahead);
      parts.forEach((part: GeoPoint[], i: number) => {
        if (part.length < 2) {
          return;
        }
        const f = new Feature();
        f.geometry.type = 'LineString';
        f.geometry.coordinates = part.map((p: GeoPoint) => [p.lng, p.lat]);
        f.properties = { 'part': names[i] };
        data.features.push(f);
      });
    }
    map.discarding.setGeoJsonSourceData(NAV, data);
  }

  private syncMe(): void {
    const map = this.map;
    if (map === undefined || !this.styleReady) {
      return;
    }
    const data = new FeatureCollection();
    const me = this.me;
    if (me !== null && this.meVisible) {
      const f = new Feature();
      f.geometry.coordinates = [me.lng, me.lat];
      f.properties = { 'accuracy': this.meAccuracy, 'cosLat': Math.cos(me.lat * Math.PI / 180), 'stale': this.meStale };
      data.features.push(f);
    }
    map.discarding.setGeoJsonSourceData(ME, data);
  }

  private moveCamera(center: GeoPoint, zoom: number | undefined, animate: boolean): void {
    const map = this.map;
    const z = Math.max(0, Math.min(22, zoom ?? this.lastCamera.zoom));
    if (map === undefined) {
      this.pendingCamera = { lat: center.lat, lng: center.lng, zoom: z, bearing: 0, pitch: 0 };
      this.lastCamera = this.pendingCamera;
      return;
    }
    map.discarding.updateCamera({
      mode: animate ? CameraUpdateMode.ease : CameraUpdateMode.jump,
      camera: {
        center: { latitude: center.lat, longitude: center.lng },
        zoom: z,
        padding: { top: this.insets.top, bottom: this.insets.bottom, left: this.insets.left, right: this.insets.right },
      },
      animation: animate ? { durationMs: 500 } : undefined,
    });
  }

  private onCameraChanged(): void {
    // At most once a frame to the listeners that follow the camera.
    if (this.frameTimer < 0 && this.listeners.some((l: MapListener) => l.onCameraChanged !== undefined)) {
      this.frameTimer = setTimeout(() => {
        this.frameTimer = -1;
        const live = this.readCamera();
        if (live === undefined) {
          return;
        }
        for (const l of this.listeners.slice()) {
          if (l.onCameraChanged !== undefined) {
            l.onCameraChanged(live);
          }
        }
      }, 16);
    }
    if (this.idleTimer >= 0) {
      clearTimeout(this.idleTimer);
    }
    this.idleTimer = setTimeout(() => {
      this.idleTimer = -1;
      const camera = this.readCamera();
      if (camera === undefined) {
        return;
      }
      this.lastCamera = camera;
      this.userMove.idle();
      this.gateExtrusions();
      hilog.info(DOMAIN, TAG, 'camera idle zoom=%{public}d bearing=%{public}d', Math.round(camera.zoom),
        Math.round(camera.bearing));
      for (const l of this.listeners.slice()) {
        if (l.onCameraIdle !== undefined) {
          l.onCameraIdle(camera);
        }
      }
    }, 250);
  }

  /** Extruded buildings only while the camera is tilted, with a gap so a small wobble does not flicker. */
  private gateExtrusions(): void {
    const map = this.map;
    if (map === undefined || !this.styleReady) {
      return;
    }
    const pitch = this.readCamera()?.pitch ?? 0;
    const want = this.extruded ? pitch >= B3D_TILT_OFF : pitch >= B3D_TILT_ON;
    if (want !== this.extruded) {
      this.extruded = want;
      map.discarding.setStyleLayerProperty(BUILDINGS_3D, 'fill-extrusion-opacity', want ? 1 : 0);
    }
  }

  private readCamera(): CameraState | undefined {
    const map = this.map;
    if (map === undefined) {
      return undefined;
    }
    try {
      const c = map.getSnapshot().view.camera;
      return { lat: c.center.latitude, lng: c.center.longitude, zoom: c.zoom, bearing: c.bearing, pitch: c.pitch };
    } catch (e) {
      return undefined;
    }
  }

  private coordinateAt(x: number, y: number): GeoPoint | null {
    const map = this.map;
    if (map === undefined) {
      return null;
    }
    try {
      const projection = MapProjectionHandle.create(map.getSnapshot().view);
      const ll: LatLng = projection.latLngForPixel({ x: x, y: y });
      projection.release();
      return { lat: ll.latitude, lng: ll.longitude };
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'no coordinate at the point: %{public}s', (e as Error).message);
      return null;
    }
  }

  /** A pin first, then a named place of the basemap (its POI layers), else null. */
  private pick(found: readonly RenderedFeature[]): MapFeature | null {
    let place: MapFeature | null = null;
    for (const rf of found) {
      const feature = rf.feature as Json;
      const props = (feature['properties'] ?? {}) as Json;
      const point = this.pointOf(feature);
      if (rf.layerId.startsWith('vela-pins')) {
        return {
          source: 'pin', id: String(props['pinId'] ?? ''), name: String(props['title'] ?? ''),
          category: '', lat: point.lat, lng: point.lng,
        };
      }
      const name = props['name'] ?? props['name:latin'] ?? props['name_en'];
      if (place === null && rf.sourceLayerId === 'poi' && name !== undefined) {
        const cls = String(props['class'] ?? '');
        const sub = String(props['subclass'] ?? '');
        place = {
          source: 'basemap', id: String(feature['id'] ?? ''), name: String(name),
          category: sub !== '' && sub !== cls ? `${cls}/${sub}` : cls, lat: point.lat, lng: point.lng,
        };
      }
    }
    return place;
  }

  private pointOf(feature: Json): GeoPoint {
    const geometry = feature['geometry'] as Json | undefined;
    if (geometry !== undefined && (geometry['type'] as string) === 'Point') {
      const c = geometry['coordinates'] as number[];
      return { lat: c[1], lng: c[0] };
    }
    return { lat: this.lastCamera.lat, lng: this.lastCamera.lng };
  }

  private emitTap(tap: MapTap): void {
    for (const l of this.listeners.slice()) {
      if (l.onTap !== undefined) {
        l.onTap(tap);
      }
    }
  }

  private centerOf(points: GeoPoint[]): GeoPoint {
    let lat = 0;
    let lng = 0;
    for (const p of points) {
      lat += p.lat;
      lng += p.lng;
    }
    return { lat: lat / points.length, lng: lng / points.length };
  }

  /** The MapView's size, vp. */
  get size(): LogicalSize | undefined {
    return this.engine?.currentSize;
  }
}
