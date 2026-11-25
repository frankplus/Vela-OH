// In memory: the trip (From, To, mode), its routes per mode from OSRM or Valhalla, the selected route and its steps.
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ParsedRoute, parseOsrm, parseValhalla } from './Parsers';
import { Fix } from './location/LocationSource';
import { Place } from './Place';
import { Route } from './Route';
import { RouteStep } from './RouteStep';
import { SearchStore } from './SearchStore';
import { SettingsStore } from './SettingsStore';
import { HttpReply, httpRequest, Res, sleep } from './Support';

const TAG = 'VelaRoute';
const DOMAIN = 0x0000;

class VhLoc {
  lat: number;
  lon: number;
  type: string = 'break';

  constructor(lat: number, lon: number) {
    this.lat = lat;
    this.lon = lon;
  }
}

class VhBicycle {
  bicycle_type: string = 'Hybrid';
  use_roads: number = 0.1;
  use_hills: number = 0.5;
}

class VhAuto {
  use_tolls?: number;
  use_highways?: number;
  use_ferry?: number;
}

class VhCostingOptions {
  bicycle?: VhBicycle;
  auto?: VhAuto;
}

class VhDirOptions {
  units: string = 'kilometers';
}

class VhRequest {
  locations: VhLoc[] = [];
  costing: string = 'auto';
  costing_options: VhCostingOptions = new VhCostingOptions();
  directions_options: VhDirOptions = new VhDirOptions();
  alternates: number = 2;
}

/**
 * The FOSSGIS OSRM request from a fix to a place. With a speed of at least 5 m/s and an accuracy of at most 30 m the
 * heading goes along as &bearings=<round heading>,65; (the destination has none).
 */
export function osrmRerouteUrl(mode: string, fix: Fix, to: Place): string {
  const profile = mode === 'walk' ? 'routed-foot/route/v1/driving' : (mode === 'bike' ? 'routed-bike/route/v1/driving' : 'routed-car/route/v1/driving');
  let url = `https://routing.openstreetmap.de/${profile}/${fix.lng},${fix.lat};${to.lng},${to.lat}?overview=full&geometries=polyline6&steps=true&alternatives=false`;
  if (fix.speedMps >= 5 && fix.accuracyM <= 30 && fix.bearingDeg >= 0) {
    url += `&bearings=${Math.round(fix.bearingDeg) % 360},65;`;
  }
  return url;
}

export class DirectionsStore {
  private static instance: DirectionsStore | null = null;

  static getInstance(): DirectionsStore {
    if (DirectionsStore.instance === null) {
      DirectionsStore.instance = new DirectionsStore();
    }
    return DirectionsStore.instance;
  }

  private fromPlace: Place | null = null;
  private toPlace: Place | null = null;
  private currentMode: string = 'drive';
  private routes: Map<string, Route[]> = new Map<string, Route[]>();
  private steps_: Map<string, RouteStep[]> = new Map<string, RouteStep[]>();
  private selected_: number = 0;

  /** Opens what the store keeps (a database, a preferences file) and loads it. Awaited once by the entry ability; a second call does nothing. */
  async init(context: common.Context): Promise<void> {
    Res.init(context);
  }

  private dropRoutes(): void {
    this.routes.clear();
    this.steps_.clear();
    this.selected_ = 0;
  }

  /** To is SearchStore.place(placeId); clears the cached routes; From becomes Your location when SearchStore has a location and From is unset. */
  setTo(placeId: string): void {
    const search = SearchStore.getInstance();
    const p = search.place(placeId);
    if (p === null) {
      hilog.warn(DOMAIN, TAG, 'setTo: unknown place');
      return;
    }
    this.toPlace = p;
    this.dropRoutes();
    if (this.fromPlace === null && search.hasUserLocation()) {
      this.fromPlace = search.userLocationPlace();
    }
  }

  /** From is that place, or Your location for my_location; clears the cached routes. */
  setFrom(placeId: string): void {
    const search = SearchStore.getInstance();
    const p = placeId === 'my_location' ? search.userLocationPlace() : search.place(placeId);
    if (p === null) {
      hilog.warn(DOMAIN, TAG, 'setFrom: unknown place');
      return;
    }
    this.fromPlace = p;
    this.dropRoutes();
  }

  /** From; null when unset (the screen shows Choose start). */
  from(): Place | null {
    return this.fromPlace;
  }

  /** To. */
  to(): Place | null {
    return this.toPlace;
  }

  /** Swaps From and To and clears the cached routes. */
  swap(): void {
    const f = this.fromPlace;
    this.fromPlace = this.toPlace;
    this.toPlace = f;
    this.dropRoutes();
  }

  /** drive, walk or bike; drive by default. */
  mode(): string {
    return this.currentMode;
  }

  /** Sets the mode and selects its fastest route. */
  setMode(mode: string): void {
    this.currentMode = mode;
    this.selected_ = 0;
  }

  private async attempt(url: string, post: boolean, body: string): Promise<HttpReply> {
    let lastError: Error = new Error('no answer');
    for (let i = 1; i <= 3; i++) {
      try {
        const r = await httpRequest(url, post, body);
        if (r.code >= 200 && r.code < 300) {
          return r;
        }
        if (r.code >= 400 && r.code < 500 && r.code !== 429) {
          throw new Error(`router status ${r.code}`);
        }
        lastError = new Error(`router status ${r.code}`);
      } catch (e) {
        const err = e as Error;
        if (err.message.indexOf('router status 4') === 0) {
          throw err;
        }
        lastError = err;
      }
      if (i < 3) {
        await sleep(200 * i);
      }
    }
    throw lastError;
  }

  private osrmUrl(mode: string, f: Place, t: Place): string {
    const profile = mode === 'walk' ? 'routed-foot/route/v1/driving' : (mode === 'bike' ? 'routed-bike/route/v1/driving' : 'routed-car/route/v1/driving');
    return `https://routing.openstreetmap.de/${profile}/${f.lng},${f.lat};${t.lng},${t.lat}?overview=full&geometries=polyline6&steps=true&alternatives=3`;
  }

  private valhallaBody(mode: string, f: Place, t: Place): string {
    const s = SettingsStore.getInstance().get();
    const req = new VhRequest();
    req.locations.push(new VhLoc(f.lat, f.lng));
    req.locations.push(new VhLoc(t.lat, t.lng));
    if (mode === 'bike') {
      req.costing = 'bicycle';
      req.costing_options.bicycle = new VhBicycle();
    } else {
      req.costing = 'auto';
      const auto = new VhAuto();
      if (s.avoidTolls) {
        auto.use_tolls = 0;
      }
      if (s.avoidHighways) {
        auto.use_highways = 0;
      }
      if (s.avoidFerries) {
        auto.use_ferry = 0;
      }
      req.costing_options.auto = auto;
    }
    return JSON.stringify(req);
  }

  /** The routes for From and To in that mode, cached until From, To or the options change. Drive with no avoid option: GET https://routing.openstreetmap.de/routed-car/route/v1/driving/<lng,lat;lng,lat>?overview=full&geometries=polyline6&steps=true&alternatives=3 (walk routed-foot, bike routed-bike unless bike lanes is on); up to three tries on a 5xx, a 429 or no answer, 200 ms times the try apart, a 4xx stops at once; each route's geometry decoded (polyline6), its steps worded as osrmPhrase (Head out on <road>, Turn left onto <road>, Take the exit toward <dest>, At the roundabout, take the 2nd exit onto <road>, Arrive at your destination or Your destination is on the left/right), via its longest named road. Drive with an avoid option, or bike with bike lanes on: POST https://valhalla1.openstreetmap.de/route (auto with use_tolls / use_highways / use_ferry 0 for the options on; bicycle with bicycle_type Hybrid, use_roads 0.1, use_hills 0.5; units kilometers, alternates 2), trip and alternates, each leg's shape and maneuvers (instruction, length km, type, street_names). At most four routes, sorted by time. Logs under the hilog tag VelaRoute: router=osrm|valhalla mode=<mode> routes n=<count> (counts only). Rejects when no route is found or the request fails. */
  async fetch(mode: string): Promise<Route[]> {
    const have = this.routes.get(mode);
    if (have !== undefined && have.length > 0) {
      return have.slice();
    }
    const f = this.fromPlace;
    const t = this.toPlace;
    if (f === null || t === null) {
      throw new Error('the trip has no start or no destination');
    }
    const s = SettingsStore.getInstance().get();
    const useValhalla = mode === 'drive' ? (s.avoidTolls || s.avoidHighways || s.avoidFerries) : (mode === 'bike' && s.bikeSafe);
    const router = useValhalla ? 'valhalla' : 'osrm';
    let parsed: ParsedRoute[];
    try {
      if (useValhalla) {
        const reply = await this.attempt('https://valhalla1.openstreetmap.de/route', true, this.valhallaBody(mode, f, t));
        parsed = parseValhalla(reply.body, mode);
      } else {
        const reply = await this.attempt(this.osrmUrl(mode, f, t), false, '');
        parsed = parseOsrm(reply.body, mode);
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'router=%{public}s mode=%{public}s failed: %{public}s', router, mode, (e as Error).message);
      throw e as Error;
    }
    parsed.sort((a: ParsedRoute, b: ParsedRoute) => a.route.durationS - b.route.durationS);
    const kept = parsed.slice(0, 4);
    const list: Route[] = [];
    for (let i = 0; i < kept.length; i++) {
      kept[i].route.id = `${mode}_${i}`;
      this.steps_.set(kept[i].route.id, kept[i].steps);
      list.push(kept[i].route);
    }
    this.routes.set(mode, list);
    if (mode === this.currentMode) {
      this.selected_ = 0;
    }
    hilog.info(DOMAIN, TAG, 'router=%{public}s mode=%{public}s routes n=%{public}d', router, mode, list.length);
    return list.slice();
  }

  /**
   * A route from the fix to the trip's To, by the router fetch(mode) uses (OSRM; Valhalla with an avoid option or for a bike).
   * 6 s at most. The first route with its worded steps (read them with stepsOf), or null on any failure. The cached routes and
   * the selection stay as they are. Logs reroute router=<osrm|valhalla> ok=<bool>.
   */
  async reroute(fix: Fix, mode: string): Promise<Route | null> {
    const t = this.toPlace;
    const s = SettingsStore.getInstance().get();
    const useValhalla = mode === 'drive' ? (s.avoidTolls || s.avoidHighways || s.avoidFerries) : (mode === 'bike' && s.bikeSafe);
    const router = useValhalla ? 'valhalla' : 'osrm';
    let result: Route | null = null;
    if (t !== null) {
      try {
        const work = this.rerouteRequest(mode, fix, t, useValhalla);
        const timeout = sleep(6000).then((): ParsedRoute[] => {
          throw new Error('reroute timed out');
        });
        const parsed = await Promise.race([work, timeout]);
        if (parsed.length > 0) {
          const first = parsed[0];
          first.route.id = `reroute_${mode}`;
          this.steps_.set(first.route.id, first.steps);
          result = first.route;
        }
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'reroute failed: %{public}s', (e as Error).message);
      }
    }
    hilog.info(DOMAIN, TAG, 'reroute router=%{public}s ok=%{public}s', router, result !== null ? 'true' : 'false');
    return result;
  }

  private async rerouteRequest(mode: string, fix: Fix, t: Place, useValhalla: boolean): Promise<ParsedRoute[]> {
    if (useValhalla) {
      const f = new Place();
      f.lat = fix.lat;
      f.lng = fix.lng;
      const reply = await httpRequest('https://valhalla1.openstreetmap.de/route', true, this.valhallaBody(mode, f, t));
      if (reply.code < 200 || reply.code >= 300) {
        throw new Error(`router status ${reply.code}`);
      }
      return parseValhalla(reply.body, mode);
    }
    const reply = await httpRequest(osrmRerouteUrl(mode, fix, t), false, '');
    if (reply.code < 200 || reply.code >= 300) {
      throw new Error(`router status ${reply.code}`);
    }
    return parseOsrm(reply.body, mode);
  }

  /** The worded steps of a route from reroute(); [] for an unknown route. */
  stepsOf(route: Route): RouteStep[] {
    return (this.steps_.get(route.id) ?? []).slice();
  }

  /** The routes fetched for that mode; [] when not fetched. */
  cached(mode: string): Route[] {
    return (this.routes.get(mode) ?? []).slice();
  }

  /** The fastest cached route's duration in seconds; -1 when not fetched. */
  modeDuration(mode: string): number {
    const list = this.routes.get(mode) ?? [];
    if (list.length === 0) {
      return -1;
    }
    return list.reduce((m: number, r: Route) => Math.min(m, r.durationS), list[0].durationS);
  }

  /** The index of the selected route in cached(mode()); 0 after a fetch. */
  selectedIndex(): number {
    return this.selected_;
  }

  /** Selects that route; an index out of range does nothing. */
  select(index: number): void {
    const list = this.routes.get(this.currentMode) ?? [];
    if (index >= 0 && index < list.length) {
      this.selected_ = index;
    }
  }

  /** The selected route of the current mode; null before a fetch. */
  selected(): Route | null {
    const list = this.routes.get(this.currentMode) ?? [];
    return this.selected_ < list.length ? list[this.selected_] : null;
  }

  /** The selected route's steps in order, the last the arrival; [] without a route. */
  steps(): RouteStep[] {
    const r = this.selected();
    if (r === null) {
      return [];
    }
    return (this.steps_.get(r.id) ?? []).slice();
  }

  /** Clears the cached routes (the route options changed). */
  invalidate(): void {
    this.dropRoutes();
  }

  /** Forgets the trip (From, To, routes) when Directions closes to the map. */
  clear(): void {
    this.fromPlace = null;
    this.toPlace = null;
    this.currentMode = 'drive';
    this.dropRoutes();
  }
}
