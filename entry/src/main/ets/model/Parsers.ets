// Pure parsers for the open services' answers: Photon, Nominatim, OSRM, Valhalla; Vela's wording of maneuvers.
import { Place } from './Place';
import { Route } from './Route';
import { RouteStep } from './RouteStep';
import { decodePolyline, Res } from './Support';

interface PhotonProps {
  osm_type?: string;
  osm_id?: number;
  name?: string;
  street?: string;
  housenumber?: string;
  city?: string;
  state?: string;
  postcode?: string;
  country?: string;
  osm_value?: string;
}

interface PhotonGeom {
  coordinates?: number[];
}

interface PhotonFeature {
  geometry?: PhotonGeom;
  properties?: PhotonProps;
}

interface PhotonResp {
  features?: PhotonFeature[];
}

/** 'bus_stop' is 'Bus stop'; 'bus/bus_stop' too (the part after the slash). */
export function inWords(raw: string): string {
  const part = raw.indexOf('/') >= 0 ? raw.substring(raw.lastIndexOf('/') + 1) : raw;
  const s = part.split('_').join(' ').trim();
  if (s.length === 0) {
    return '';
  }
  return s.substring(0, 1).toUpperCase() + s.substring(1);
}

function joinParts(parts: string[]): string {
  return parts.filter((p: string) => p.length > 0).join(', ');
}

function streetLine(street: string, number: string): string {
  if (street.length === 0) {
    return '';
  }
  return number.length > 0 ? `${number} ${street}` : street;
}

/** Photon's GeoJSON to places: named features by their name and osm_value, unnamed ones as Address. */
export function parsePhoton(text: string): Place[] {
  const resp = JSON.parse(text) as PhotonResp;
  const out: Place[] = [];
  const features = resp.features ?? [];
  for (const f of features) {
    const c = f.geometry?.coordinates;
    const p = f.properties;
    if (c === undefined || c.length < 2 || p === undefined) {
      continue;
    }
    const place = new Place();
    place.source = 'photon';
    place.lat = c[1];
    place.lng = c[0];
    place.id = `${p.osm_type ?? 'X'}${p.osm_id ?? Math.round(c[1] * 1e5) + '_' + Math.round(c[0] * 1e5)}`;
    const street = streetLine(p.street ?? '', p.housenumber ?? '');
    const name = p.name ?? '';
    place.osmValue = p.osm_value ?? '';
    if (name.length > 0) {
      place.name = name;
      place.category = inWords(place.osmValue);
      place.address = joinParts([street, p.city ?? '', p.state ?? '', p.postcode ?? '', p.country ?? '']);
    } else {
      if (street.length === 0) {
        continue;
      }
      place.name = street;
      place.category = Res.get('search_store_address');
      place.address = joinParts([p.city ?? '', p.state ?? '', p.postcode ?? '', p.country ?? '']);
    }
    out.push(place);
  }
  return out;
}

interface NominatimAddress {
  house_number?: string;
  road?: string;
  city?: string;
  town?: string;
  village?: string;
  hamlet?: string;
  suburb?: string;
  state?: string;
  postcode?: string;
}

interface NominatimResp {
  display_name?: string;
  address?: NominatimAddress;
}

export class NominatimResult {
  /** The address line. */
  address: string = '';
  /** House number and road, else the road, else empty (a dropped pin's name). */
  name: string = '';
}

export function parseNominatim(text: string): NominatimResult {
  const resp = JSON.parse(text) as NominatimResp;
  const out = new NominatimResult();
  const a = resp.address;
  if (a === undefined) {
    out.address = resp.display_name ?? '';
    return out;
  }
  const street = streetLine(a.road ?? '', a.house_number ?? '');
  out.name = street;
  const locality = a.city ?? a.town ?? a.village ?? a.hamlet ?? a.suburb ?? '';
  const line = joinParts([street, locality, a.state ?? '', a.postcode ?? '']);
  out.address = line.length > 0 ? line : (resp.display_name ?? '');
  return out;
}

// ---- Vela's words for a maneuver ----

function ordinal(n: number): string {
  if (n >= 1 && n <= 3) {
    return Res.get(`directions_store_ord_${n}`);
  }
  return Res.get('directions_store_ord_n', n);
}

function withRoad(base: string, road: string): string {
  return road.length > 0 ? Res.get(`directions_store_${base}`, road) : Res.get(`directions_store_${base}_plain`);
}

/** As Vela's osrmPhrase: Head out on <road>, Turn left onto <road>, Take the exit toward <dest>, roundabout exits, arrival. */
export function osrmPhrase(typeIn: string, mod: string, road: string, dest: string, rbExit: number): string {
  if (typeIn === 'ferry') {
    return Res.get('directions_store_ferry');
  }
  const type = typeIn === 'notification' ? 'continue' : typeIn;
  if (type === 'arrive') {
    if (mod.indexOf('left') >= 0) {
      return Res.get('directions_store_arrive_left');
    }
    if (mod.indexOf('right') >= 0) {
      return Res.get('directions_store_arrive_right');
    }
    return Res.get('directions_store_arrive');
  }
  const m = mod.trim();
  if (m === 'uturn' && (type === 'continue' || type === 'new name' || type === 'turn' || type === 'end of road')) {
    return withRoad('uturn', road);
  }
  if (type === 'depart') {
    return withRoad('head', road);
  }
  if (type === 'roundabout' || type === 'rotary' || type === 'roundabout turn') {
    if (rbExit > 0) {
      return road.length > 0 ? Res.get('directions_store_roundabout', ordinal(rbExit), road) : Res.get('directions_store_roundabout_plain', ordinal(rbExit));
    }
    return withRoad('straight', road);
  }
  if (type === 'merge') {
    return withRoad('merge', road);
  }
  if (type === 'on ramp' || type === 'off ramp' || type === 'exit') {
    if (dest.length > 0) {
      return Res.get('directions_store_exit_toward', dest);
    }
    return road.length > 0 ? Res.get('directions_store_exit_onto', road) : Res.get('directions_store_exit_plain');
  }
  if (m === 'left' || m === 'right' || m === 'slight left' || m === 'slight right' || m === 'sharp left' || m === 'sharp right') {
    return withRoad(m.split(' ').join('_'), road);
  }
  return withRoad('straight', road);
}

// ---- OSRM ----

interface OsrmManeuver {
  type?: string;
  modifier?: string;
  location?: number[];
  exit?: number;
}

interface OsrmStep {
  distance?: number;
  name?: string;
  ref?: string;
  destinations?: string;
  maneuver?: OsrmManeuver;
}

interface OsrmLeg {
  steps?: OsrmStep[];
}

interface OsrmRoute {
  duration?: number;
  distance?: number;
  geometry?: string;
  legs?: OsrmLeg[];
}

interface OsrmResp {
  code?: string;
  routes?: OsrmRoute[];
}

export class ParsedRoute {
  route: Route = new Route();
  steps: RouteStep[] = [];
}

/** OSRM's route answer (polyline6, steps=true) to routes with worded steps and their via road. Throws when there is no route. */
export function parseOsrm(text: string, mode: string): ParsedRoute[] {
  const resp = JSON.parse(text) as OsrmResp;
  if (resp.code !== 'Ok' || resp.routes === undefined || resp.routes.length === 0) {
    throw new Error('no route');
  }
  const out: ParsedRoute[] = [];
  for (const r of resp.routes) {
    const pr = new ParsedRoute();
    const route = pr.route;
    route.mode = mode;
    route.durationS = r.duration ?? 0;
    route.distanceM = r.distance ?? 0;
    const pts = decodePolyline(r.geometry ?? '', 6);
    route.lats = pts.lats;
    route.lngs = pts.lngs;
    const roadLen = new Map<string, number>();
    let idx = 0;
    for (const leg of (r.legs ?? [])) {
      for (const s of (leg.steps ?? [])) {
        const man = s.maneuver;
        const road = (s.name ?? '').length > 0 ? (s.name ?? '') : (s.ref ?? '');
        const dest = (s.destinations ?? '').split(',')[0].trim();
        const step = new RouteStep();
        step.index = idx++;
        step.maneuverType = man?.type ?? '';
        step.modifier = man?.modifier ?? '';
        step.distanceM = s.distance ?? 0;
        const loc = man?.location;
        if (loc !== undefined && loc.length >= 2) {
          step.lng = loc[0];
          step.lat = loc[1];
        }
        step.instruction = osrmPhrase(step.maneuverType, step.modifier, road, dest, man?.exit ?? 0);
        pr.steps.push(step);
        if ((s.name ?? '').length > 0) {
          roadLen.set(s.name ?? '', (roadLen.get(s.name ?? '') ?? 0) + (s.distance ?? 0));
        }
      }
    }
    route.via = longest(roadLen);
    out.push(pr);
  }
  return out;
}

function longest(lens: Map<string, number>): string {
  let best = '';
  let bestLen = -1;
  lens.forEach((len: number, name: string) => {
    if (len > bestLen) {
      bestLen = len;
      best = name;
    }
  });
  return best;
}

// ---- Valhalla ----

interface VhManeuver {
  instruction?: string;
  length?: number;
  type?: number;
  street_names?: string[];
  begin_shape_index?: number;
}

interface VhLeg {
  shape?: string;
  maneuvers?: VhManeuver[];
}

interface VhSummary {
  time?: number;
  length?: number;
}

interface VhTrip {
  legs?: VhLeg[];
  summary?: VhSummary;
}

interface VhAlt {
  trip?: VhTrip;
}

interface VhResp {
  trip?: VhTrip;
  alternates?: VhAlt[];
}

class VhKind {
  type: string = 'continue';
  modifier: string = '';
}

function vhKind(t: number): VhKind {
  const k = new VhKind();
  switch (t) {
    case 1: case 2: case 3: k.type = 'depart'; break;
    case 4: k.type = 'arrive'; break;
    case 5: k.type = 'arrive'; k.modifier = 'right'; break;
    case 6: k.type = 'arrive'; k.modifier = 'left'; break;
    case 9: k.type = 'turn'; k.modifier = 'slight right'; break;
    case 10: k.type = 'turn'; k.modifier = 'right'; break;
    case 11: k.type = 'turn'; k.modifier = 'sharp right'; break;
    case 12: case 13: k.type = 'turn'; k.modifier = 'uturn'; break;
    case 14: k.type = 'turn'; k.modifier = 'sharp left'; break;
    case 15: k.type = 'turn'; k.modifier = 'left'; break;
    case 16: k.type = 'turn'; k.modifier = 'slight left'; break;
    case 17: k.type = 'on ramp'; k.modifier = 'straight'; break;
    case 18: k.type = 'on ramp'; k.modifier = 'right'; break;
    case 19: k.type = 'on ramp'; k.modifier = 'left'; break;
    case 20: k.type = 'off ramp'; k.modifier = 'right'; break;
    case 21: k.type = 'off ramp'; k.modifier = 'left'; break;
    case 23: k.type = 'fork'; k.modifier = 'slight right'; break;
    case 24: k.type = 'fork'; k.modifier = 'slight left'; break;
    case 25: k.type = 'merge'; break;
    case 26: k.type = 'roundabout'; break;
    case 28: case 29: k.type = 'ferry'; break;
    default: k.type = 'continue'; k.modifier = 'straight'; break;
  }
  return k;
}

function parseVhTrip(trip: VhTrip, mode: string): ParsedRoute {
  const pr = new ParsedRoute();
  const route = pr.route;
  route.mode = mode;
  route.durationS = trip.summary?.time ?? 0;
  route.distanceM = (trip.summary?.length ?? 0) * 1000;
  const roadLen = new Map<string, number>();
  let idx = 0;
  for (const leg of (trip.legs ?? [])) {
    const pts = decodePolyline(leg.shape ?? '', 6);
    const base = route.lats.length;
    for (let i = 0; i < pts.lats.length; i++) {
      route.lats.push(pts.lats[i]);
      route.lngs.push(pts.lngs[i]);
    }
    for (const m of (leg.maneuvers ?? [])) {
      const kind = vhKind(m.type ?? 0);
      const step = new RouteStep();
      step.index = idx++;
      step.instruction = m.instruction ?? '';
      step.maneuverType = kind.type;
      step.modifier = kind.modifier;
      step.distanceM = (m.length ?? 0) * 1000;
      const at = base + (m.begin_shape_index ?? 0);
      if (at >= 0 && at < route.lats.length) {
        step.lat = route.lats[at];
        step.lng = route.lngs[at];
      }
      pr.steps.push(step);
      const names = m.street_names ?? [];
      if (names.length > 0) {
        roadLen.set(names[0], (roadLen.get(names[0]) ?? 0) + step.distanceM);
      }
    }
  }
  route.via = longest(roadLen);
  return pr;
}

/** Valhalla's trip and alternates to routes. Throws when there is no trip. */
export function parseValhalla(text: string, mode: string): ParsedRoute[] {
  const resp = JSON.parse(text) as VhResp;
  if (resp.trip === undefined) {
    throw new Error('no route');
  }
  const out: ParsedRoute[] = [parseVhTrip(resp.trip, mode)];
  for (const alt of (resp.alternates ?? [])) {
    if (alt.trip !== undefined) {
      out.push(parseVhTrip(alt.trip, mode));
    }
  }
  return out;
}
