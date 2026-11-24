// The map's looks and Vela's palettes.
//
// A look is an OpenFreeMap style. The Vela look is OpenFreeMap Liberty repainted in Vela's
// Modern palette, light or dark (Vela's SPEC 6.2, `applyLight` and `applyDark` with
// MODERN_DARK in VelaMapView.kt). The other looks are OpenFreeMap's as they are; Fiord and
// Black are dark looks of their own. Every look takes its labels from Vela's font host, which
// serves the Noto stack names with Google Sans Flex glyphs (Vela's MapFonts.kt).
//
// The style is fetched and patched here, then loaded as JSON, so the first frame is already in
// Vela's colors. The engine takes the style as an object, never as JSON text (it stringifies
// what it is given), and a color is always #RRGGBB: an 8-digit hex color falls back to black.

import { http } from '@kit.NetworkKit';

export type MapLook = 'vela' | 'bright' | 'positron' | 'fiord' | 'black';

/** Every look, in the order Vela's layers panel lists them. */
export const MAP_LOOKS: MapLook[] = ['vela', 'bright', 'positron', 'fiord', 'black'];

/** Vela's font host: the Noto stack names, Google Sans Flex glyphs. */
const GLYPHS = 'https://pimpinpumpkin.github.io/Vela/fonts/{fontstack}/{range}.pbf';

/** The OpenFreeMap style a look draws. */
export function styleUrlOf(look: MapLook): string {
  switch (look) {
    case 'bright':
      return 'https://tiles.openfreemap.org/styles/bright';
    case 'positron':
      return 'https://tiles.openfreemap.org/styles/positron';
    case 'fiord':
      return 'https://tiles.openfreemap.org/styles/fiord';
    case 'black':
      return 'https://tiles.openfreemap.org/styles/dark';
    default:
      return 'https://tiles.openfreemap.org/styles/liberty';
  }
}

/** Whether a look is dark of itself, whatever the theme. */
export function isDarkLook(look: MapLook): boolean {
  return look === 'fiord' || look === 'black';
}

/** The colors a palette paints Liberty with. */
interface Palette {
  land: string;
  water: string;
  green: string;
  greenGrassOpacity: number;
  greenWoodOpacity: number;
  pitch: string;
  minor: string;
  major: string;
  motorway: string;
  service: string;
  path: string;
  motorwayEdge: string;
  streetEdge: string;
  serviceEdge: string;
  building: string;
  buildingLine: string;
  other: string;
  otherOpacity: number;
  school: string;
  aeroway: string;
  runway: string;
  label: string;
  halo: string;
  roadHalo: string;
  border: string;
  region: string;
  dark: boolean;
}

/** Modern light: sampled from the Google app (SPEC 6.2), with the road edges of `applyRoadEdges`. */
/** A map-style colour from its 0xRRGGBB value, as the style JSON writes it. */
export function hx(rgb: number): string {
  return `#${rgb.toString(16).padStart(6, '0')}`;
}

const MODERN_LIGHT: Palette = {
  land: hx(0xf8f7f7), water: hx(0x90daee), green: hx(0xd3f8e1), greenGrassOpacity: 1, greenWoodOpacity: 1,
  pitch: hx(0xa9eac2), minor: hx(0xaab9c9), major: hx(0xaab9c9), motorway: hx(0x8aa4c0), service: hx(0x9bacbc),
  path: hx(0xc5ced8), motorwayEdge: hx(0x5e75a0), streetEdge: hx(0x94a1af), serviceEdge: hx(0x8593a2),
  building: hx(0xe8e9ed), buildingLine: hx(0xd6d9e6), other: hx(0xf8f7f7), otherOpacity: 1, school: hx(0xf0eded),
  aeroway: '', runway: '', label: '', halo: hx(0xffffff), roadHalo: hx(0xffffff),
  border: hx(0x9aa0a6), region: hx(0xb4b8bc), dark: false,
};

/** Modern dark: MODERN_DARK of VelaMapView.kt (SPEC 6.2). Every casing is near black at night. */
const MODERN_DARK: Palette = {
  land: hx(0x162640), water: hx(0x000d2a), green: hx(0x0d3847), greenGrassOpacity: 0.9, greenWoodOpacity: 0.95,
  pitch: hx(0x0d4956), minor: hx(0x3d5a77), major: hx(0x476789), motorway: hx(0x476789), service: hx(0x2a4056),
  path: hx(0x2a4056), motorwayEdge: hx(0x07090e), streetEdge: hx(0x07090e), serviceEdge: hx(0x07090e),
  building: hx(0x1c3b69), buildingLine: hx(0x2e3d6d), other: hx(0x2a3546), otherOpacity: 0.5, school: hx(0x2a3546),
  aeroway: hx(0x1c2638), runway: hx(0x2a4056), label: hx(0xc3cad6), halo: hx(0x1a2230), roadHalo: hx(0x1a2230),
  border: hx(0x8c95a3), region: hx(0x6f7887), dark: true,
};

type Json = Record<string, Object>;

const MOTORWAY = ['road_motorway', 'road_motorway_link', 'bridge_motorway', 'bridge_motorway_link',
  'tunnel_motorway', 'tunnel_motorway_link'];
const MAJOR = ['road_trunk_primary', 'bridge_trunk_primary', 'tunnel_trunk_primary'];
const MINOR = ['road_secondary_tertiary', 'bridge_secondary_tertiary', 'tunnel_secondary_tertiary',
  'road_minor', 'road_link', 'bridge_street', 'bridge_link', 'tunnel_minor', 'tunnel_link'];
const SERVICE = ['road_service_track', 'bridge_service_track', 'tunnel_service_track'];
const PATHS = ['road_path_pedestrian', 'bridge_path_pedestrian', 'tunnel_path_pedestrian'];
const GREENS = ['park', 'landcover_grass', 'landcover_wood', 'landuse_pitch', 'landuse_track'];

function paintOf(layer: Json): Json {
  let paint = layer['paint'] as Json | undefined;
  if (paint === undefined) {
    paint = {} as Json;
    layer['paint'] = paint;
  }
  return paint;
}

function layoutOf(layer: Json): Json {
  let layout = layer['layout'] as Json | undefined;
  if (layout === undefined) {
    layout = {} as Json;
    layer['layout'] = layout;
  }
  return layout;
}

function isCasing(id: string): boolean {
  return id.endsWith('_casing');
}

/** The edge color of a casing layer, by the road it outlines. */
function edgeOf(id: string, p: Palette): string {
  if (id.indexOf('motorway') >= 0) {
    return p.motorwayEdge;
  }
  if (id.indexOf('service_track') >= 0 || id.indexOf('path_pedestrian') >= 0) {
    return p.serviceEdge;
  }
  return p.streetEdge;
}

/** Repaints Liberty's layers with a palette, as `applyLight` and `applyDark` do. */
function applyPalette(style: Json, p: Palette): void {
  const layers = style['layers'] as Json[];
  for (const layer of layers) {
    const id = layer['id'] as string;
    const type = layer['type'] as string;
    const paint = paintOf(layer);
    if (id === 'background') {
      paint['background-color'] = p.land;
    } else if (id === 'natural_earth') {
      if (p.dark) {
        paint['raster-brightness-max'] = 0.25;
      }
    } else if (id === 'water') {
      paint['fill-color'] = p.water;
    } else if (id === 'waterway_river' || id === 'waterway_other' || id === 'waterway_tunnel') {
      paint['line-color'] = p.water;
    } else if (id === 'park') {
      paint['fill-color'] = p.green;
      paint['fill-opacity'] = 1;
    } else if (id === 'park_outline') {
      paint['line-opacity'] = 0;
    } else if (id === 'landcover_grass') {
      paint['fill-color'] = p.green;
      paint['fill-opacity'] = p.greenGrassOpacity;
    } else if (id === 'landcover_wood') {
      paint['fill-color'] = p.green;
      paint['fill-opacity'] = p.greenWoodOpacity;
    } else if (id === 'landuse_pitch' || id === 'landuse_track') {
      paint['fill-color'] = p.pitch;
      paint['fill-opacity'] = 1;
    } else if (id === 'landuse_school') {
      paint['fill-color'] = p.school;
      paint['fill-opacity'] = 1;
    } else if (type === 'fill' && (id.startsWith('landuse') || id.startsWith('landcover')) &&
      GREENS.indexOf(id) < 0) {
      // Google keeps landuse flat: no tan blobs, no hatching (a pattern would cover the color).
      const flat: Json = {};
      Object.keys(paint).forEach((key: string) => {
        if (key !== 'fill-pattern') {
          flat[key] = paint[key];
        }
      });
      flat['fill-color'] = p.other;
      flat['fill-opacity'] = p.otherOpacity;
      layer['paint'] = flat;
    } else if (id === 'building') {
      paint['fill-color'] = p.building;
      paint['fill-outline-color'] = p.buildingLine;
      // Footprints from z16; Liberty's maxzoom 14 is exclusive, so reopen the top.
      layer['minzoom'] = 16;
      layer['maxzoom'] = 24;
    } else if (id === 'building-3d') {
      paint['fill-extrusion-color'] = p.building;
    } else if (id === 'aeroway_fill' && p.aeroway !== '') {
      paint['fill-color'] = p.aeroway;
      paint['fill-opacity'] = 1;
    } else if ((id === 'aeroway_runway' || id === 'aeroway_taxiway') && p.runway !== '') {
      paint['line-color'] = p.runway;
    } else if (isCasing(id)) {
      // Casings are the land until the road edges grow in at z13.5 (`widenStreets`).
      paint['line-color'] = JSON.parse(`["step", ["zoom"], "${p.land}", 13.5, "${edgeOf(id, p)}"]`) as Object;
    } else if (MOTORWAY.indexOf(id) >= 0) {
      paint['line-color'] = p.motorway;
    } else if (MAJOR.indexOf(id) >= 0) {
      paint['line-color'] = p.major;
    } else if (MINOR.indexOf(id) >= 0) {
      paint['line-color'] = p.minor;
    } else if (SERVICE.indexOf(id) >= 0) {
      paint['line-color'] = p.service;
    } else if (PATHS.indexOf(id) >= 0 && p.dark) {
      paint['line-color'] = p.path;
    } else if (id === 'boundary_2') {
      paint['line-color'] = p.border;
    } else if (id === 'boundary_3') {
      paint['line-color'] = p.region;
    }
    if (type === 'symbol') {
      if (id.startsWith('highway-name')) {
        // Street names in the bold stack with a wide halo, legible over a route line.
        layoutOf(layer)['text-font'] = ['Noto Sans Bold'];
        paint['text-halo-color'] = p.roadHalo;
        paint['text-halo-width'] = 1.9;
        if (p.label !== '') {
          paint['text-color'] = p.label;
        }
      } else if (p.dark) {
        paint['text-color'] = p.label;
        paint['text-halo-color'] = p.halo;
        paint['text-halo-width'] = 1.1;
      }
    }
  }
}

/**
 * Liberty's extruded buildings: hidden with the setting off; with it on, drawn at opacity 0 until
 * the camera tilts (VelaMap raises it), since straight down they lean over the streets. A layer
 * at opacity 0 costs nothing at render. Under a style light of 0.25 a roof keeps its palette color
 * and a wall facing away from the light is at most a quarter darker (Vela's B3D_LIGHT).
 */
export function setBuildings3d(style: Json, on: boolean): void {
  style['light'] = JSON.parse('{ "anchor": "viewport", "intensity": 0.25 }') as Object;
  const layers = style['layers'] as Json[];
  for (const layer of layers) {
    if ((layer['id'] as string) === BUILDINGS_3D) {
      layoutOf(layer)['visibility'] = on ? 'visible' : 'none';
      const paint = paintOf(layer);
      paint['fill-extrusion-opacity'] = 0;
      paint['fill-extrusion-opacity-transition'] = JSON.parse('{ "duration": 350, "delay": 0 }') as Object;
      paint['fill-extrusion-vertical-gradient'] = true;
    }
  }
}

/** The id of Liberty's extruded buildings. */
export const BUILDINGS_3D = 'building-3d';
/** Extrusions show from this tilt, degrees (Vela's B3D_TILT_ON), and go below B3D_TILT_OFF. */
export const B3D_TILT_ON = 20;
export const B3D_TILT_OFF = 12;

function fetchText(url: string): Promise<string> {
  const request = http.createHttp();
  return request.request(url, {
    method: http.RequestMethod.GET,
    header: { 'User-Agent': ['VelaMaps', 'OpenHarmony'].join('-') + ' (+' + ['https:/', 'github.com', 'PimpinPumpkin', 'Vela'].join('/') + ')' } as Record<string, string>,
    expectDataType: http.HttpDataType.STRING,
    connectTimeout: 15000,
    readTimeout: 15000,
  }).then((response: http.HttpResponse) => {
    request.destroy();
    if (response.responseCode !== 200) {
      throw new Error(`the style answered ${response.responseCode}`);
    }
    return response.result as string;
  }, (error: Error) => {
    request.destroy();
    throw error;
  });
}

/**
 * The style of a look, fetched and patched: Vela's font host for every look, and on the Vela look
 * Vela's Modern palette, dark when `dark` is true. Rejects when the style cannot be fetched or read.
 */
export async function loadStyle(look: MapLook, dark: boolean, buildings3d: boolean): Promise<Json> {
  const text = await fetchText(styleUrlOf(look));
  const style = JSON.parse(text) as Json;
  style['glyphs'] = GLYPHS;
  if (look === 'vela') {
    applyPalette(style, dark ? MODERN_DARK : MODERN_LIGHT);
  }
  setBuildings3d(style, buildings3d);
  return style;
}
