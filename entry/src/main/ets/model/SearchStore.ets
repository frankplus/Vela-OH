// In memory: places passed by id, the query and its results, the location, the pick target; Photon and Nominatim.
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { i18n } from '@kit.LocalizationKit';
import { MapFeature, VelaMap } from '../map/VelaMap';
import { HistoryStore } from './HistoryStore';
import { NominatimResult, parseNominatim, parsePhoton, inWords } from './Parsers';
import { Place } from './Place';
import { RecentPlace } from './RecentPlace';
import { SavedPlace } from './SavedPlace';
import { SavedStore } from './SavedStore';
import { haversine, httpRequest, HttpReply, Res, sleep } from './Support';
import { Suggestion } from './Suggestion';

const TAG = 'SearchStore';
const DOMAIN = 0x0000;

const KINDS: string[] = ['restaurants', 'coffee', 'gas', 'groceries', 'things_to_do', 'hotels', 'bars', 'pharmacy', 'parking', 'parks'];

export class SearchStore {
  private static instance: SearchStore | null = null;

  static getInstance(): SearchStore {
    if (SearchStore.instance === null) {
      SearchStore.instance = new SearchStore();
    }
    return SearchStore.instance;
  }

  private remembered: Map<string, Place> = new Map<string, Place>();
  private queryText: string = '';
  private kind: string = '';
  private found: Place[] = [];
  private failed: boolean = false;
  private hasLocation: boolean = false;
  private userLat: number = 0;
  private userLng: number = 0;
  private target: string = '';
  private lastNominatim: number = 0;

  /** Opens what the store keeps (a database, a preferences file) and loads it. Awaited once by the entry ability; a second call does nothing. */
  async init(context: common.Context): Promise<void> {
    Res.init(context);
  }

  /** Keeps the place under its id so place(id) returns it. */
  remember(place: Place): void {
    this.remembered.set(place.id, place);
  }

  /** The remembered place with this id; null for an unknown id. */
  place(id: string): Place | null {
    return this.remembered.get(id) ?? null;
  }

  private bias(): string {
    const cam = VelaMap.shared().camera;
    let q = '';
    if (cam.zoom >= 10) {
      q += `&lat=${cam.lat}&lon=${cam.lng}`;
    }
    try {
      const lang = i18n.System.getSystemLanguage().split('-')[0];
      if (lang === 'en' || lang === 'de' || lang === 'fr') {
        q += `&lang=${lang}`;
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'language unknown: %{public}s', JSON.stringify(e));
    }
    return q;
  }

  private async photon(text: string, limit: number): Promise<Place[]> {
    const url = `https://photon.komoot.io/api/?q=${encodeURIComponent(text)}&limit=${limit}${this.bias()}`;
    const reply: HttpReply = await httpRequest(url, false, '');
    if (reply.code < 200 || reply.code >= 300) {
      throw new Error(`photon status ${reply.code}`);
    }
    const places = parsePhoton(reply.body);
    for (const p of places) {
      this.remember(p);
    }
    return places;
  }

  private static dup(list: Suggestion[], p: Place): boolean {
    return list.some((s: Suggestion) => s.name.toLowerCase() === p.name.toLowerCase() && s.address === p.address);
  }

  private suggestion(p: Place, source: string): Suggestion {
    const s = new Suggestion();
    s.placeId = p.id;
    s.name = p.name;
    s.address = p.address;
    s.distanceM = this.distanceMeters(p);
    s.source = source;
    s.fillText = p.name;
    return s;
  }

  /** Under two characters: []. Else the saved places, Home, Work and recent places whose name contains the text (case-insensitive) first (source saved or recent), then Photon's answer to GET https://photon.komoot.io/api/?q=<text>&limit=8 with &lat=&lon= of the map's center when VelaMap.shared().camera.zoom is 10 or more, &lang= only for en, de or fr; each feature becomes a remembered Place (a named feature: its name and its osm_value in words as category, bus_stop is Bus stop; an unnamed one: Address, named by its number and street; address: street and number, then city, state, postcode, country, joined by commas), duplicates of the local matches dropped. distanceM from the user's location, -1 without one. Photon failing: the local matches, and the screen shows the offline line (lastSearchFailed). */
  async suggest(text: string): Promise<Suggestion[]> {
    const t = text.trim();
    if (t.length < 2) {
      return [];
    }
    const low = t.toLowerCase();
    const out: Suggestion[] = [];
    const saved = SavedStore.getInstance();
    const locals: SavedPlace[] = [];
    const home = saved.home();
    const work = saved.work();
    if (home !== null) {
      locals.push(home);
    }
    if (work !== null) {
      locals.push(work);
    }
    for (const s of saved.list()) {
      locals.push(s);
    }
    for (const s of locals) {
      if (s.name.toLowerCase().indexOf(low) >= 0) {
        const p = saved.toPlace(s);
        if (!SearchStore.dup(out, p)) {
          out.push(this.suggestion(p, 'saved'));
        }
      }
    }
    const history = HistoryStore.getInstance();
    for (const r of history.recentPlaces()) {
      if (r.name.toLowerCase().indexOf(low) >= 0) {
        const p = history.toPlace(r);
        if (!SearchStore.dup(out, p)) {
          out.push(this.suggestion(p, 'recent'));
        }
      }
    }
    try {
      const places = await this.photon(t, 8);
      this.failed = false;
      for (const p of places) {
        if (!SearchStore.dup(out, p)) {
          out.push(this.suggestion(p, 'photon'));
        }
      }
    } catch (e) {
      this.failed = true;
      hilog.error(DOMAIN, TAG, 'photon failed: %{public}s', JSON.stringify(e));
    }
    return out;
  }

  /** Whether the last Photon request failed. */
  lastSearchFailed(): boolean {
    return this.failed;
  }

  /** The next runQuery is a text query for this text. */
  setQuery(text: string): void {
    this.queryText = text.trim();
    this.kind = '';
  }

  /** kind is restaurants, coffee, gas, groceries, things_to_do, hotels, bars, pharmacy, parking or parks; the next runQuery is the basemap's places of that kind. */
  setCategory(kind: string): void {
    this.kind = kind;
    this.queryText = '';
  }

  /** Whether the current query is a category. */
  isCategory(): boolean {
    return this.kind.length > 0;
  }

  /** The text of the current text query; empty for a category. */
  query(): string {
    return this.kind.length > 0 ? '' : this.queryText;
  }

  /** The current category's kind; empty for a text query. */
  categoryKind(): string {
    return this.kind;
  }

  /** The ten kinds in the chip order: restaurants, coffee, gas, groceries, things_to_do, hotels, bars, pharmacy, parking, parks. */
  chipKinds(): string[] {
    return KINDS.slice();
  }

  /** Restaurants, Coffee, Gas, Groceries, Things to do, Hotels, Bars, Pharmacy, Parking, Parks. */
  categoryLabel(kind: string): Resource {
    switch (kind) {
      case 'restaurants': return $r('app.string.search_store_cat_restaurants');
      case 'coffee': return $r('app.string.search_store_cat_coffee');
      case 'gas': return $r('app.string.search_store_cat_gas');
      case 'groceries': return $r('app.string.search_store_cat_groceries');
      case 'things_to_do': return $r('app.string.search_store_cat_things_to_do');
      case 'hotels': return $r('app.string.search_store_cat_hotels');
      case 'bars': return $r('app.string.search_store_cat_bars');
      case 'pharmacy': return $r('app.string.search_store_cat_pharmacy');
      case 'parking': return $r('app.string.search_store_cat_parking');
      default: return $r('app.string.search_store_cat_parks');
    }
  }

  /** The OpenMapTiles classes: restaurants restaurant, fast_food; coffee cafe; gas fuel; groceries grocery; things_to_do attraction, museum, cinema, theatre, zoo; hotels lodging; bars bar, beer; pharmacy pharmacy; parking parking; parks park. */
  categoryClasses(kind: string): string[] {
    switch (kind) {
      case 'restaurants': return ['restaurant', 'fast_food'];
      case 'coffee': return ['cafe'];
      case 'gas': return ['fuel'];
      case 'groceries': return ['grocery'];
      case 'things_to_do': return ['attraction', 'museum', 'cinema', 'theatre', 'zoo'];
      case 'hotels': return ['lodging'];
      case 'bars': return ['bar', 'beer'];
      case 'pharmacy': return ['pharmacy'];
      case 'parking': return ['parking'];
      case 'parks': return ['park'];
      default: return [];
    }
  }

  /** A text query: Photon with limit 20, biased to the map's center as in suggest, places as in suggest. A category: when the camera's zoom is under 14, jumpTo its center at zoom 14 and wait 2.5 s for the tiles; then VelaMap.placesInView(categoryClasses(kind), 30), each a remembered Place with source basemap and the class in words as category. The result is kept (results()) and returned, nearest the map's center first for a category, Photon's order for text. Rejects on a network failure. */
  async runQuery(): Promise<Place[]> {
    if (this.kind.length > 0) {
      const map = VelaMap.shared();
      if (map.camera.zoom < 14) {
        map.jumpTo({ lat: map.camera.lat, lng: map.camera.lng }, 14);
        await sleep(2500);
      }
      const features: MapFeature[] = await map.placesInView(this.categoryClasses(this.kind), 30);
      const cam = map.camera;
      const places: Place[] = features.map((f: MapFeature) => this.fromFeature(f));
      places.sort((a: Place, b: Place) => haversine(cam.lat, cam.lng, a.lat, a.lng) - haversine(cam.lat, cam.lng, b.lat, b.lng));
      this.found = places;
      this.failed = false;
      return places.slice();
    }
    if (this.queryText.length === 0) {
      this.found = [];
      return [];
    }
    try {
      const places = await this.photon(this.queryText, 20);
      this.failed = false;
      this.found = places;
      return places.slice();
    } catch (e) {
      this.failed = true;
      hilog.error(DOMAIN, TAG, 'search failed: %{public}s', JSON.stringify(e));
      throw e as Error;
    }
  }

  private fromFeature(f: MapFeature): Place {
    const p = this.fromMapFeature(f.name, f.category, f.lat, f.lng);
    if (f.id.length > 0) {
      this.remembered.delete(p.id);
      p.id = `b${f.id}`;
      this.remember(p);
    }
    return p;
  }

  /** The last runQuery's places; [] before. */
  results(): Place[] {
    return this.found.slice();
  }

  /** A remembered Place (source basemap) for a tapped basemap feature; category is the class/subclass in words (bus/bus_stop is Bus stop); the address empty until describe. */
  fromMapFeature(name: string, category: string, lat: number, lng: number): Place {
    const p = new Place();
    p.id = `b${lat.toFixed(5)}_${lng.toFixed(5)}`;
    p.name = name;
    p.category = inWords(category);
    p.lat = lat;
    p.lng = lng;
    p.source = 'basemap';
    this.remember(p);
    return p;
  }

  /** A remembered Place with id dropped, name empty (the screen shows Dropped pin), source dropped, category empty. */
  dropPin(lat: number, lng: number): Place {
    const p = new Place();
    p.id = 'dropped';
    p.lat = lat;
    p.lng = lng;
    p.source = 'dropped';
    this.remember(p);
    return p;
  }

  /** For a place without an address: GET https://nominatim.openstreetmap.org/reverse?format=jsonv2&addressdetails=1&zoom=18&lat=&lon= with Accept-Language en, at most one request a second; address line from address: house_number and road, then city, town, village, hamlet or suburb, state, postcode, else display_name; a dropped pin is named house_number and road (else road, else keeps the empty name). Updates and returns the remembered place; null for an unknown id or a failed request. */
  async describe(id: string): Promise<Place | null> {
    const p = this.place(id);
    if (p === null) {
      return null;
    }
    try {
      const wait = this.lastNominatim + 1000 - Date.now();
      this.lastNominatim = Date.now() + Math.max(0, wait);
      if (wait > 0) {
        await sleep(wait);
      }
      const url = `https://nominatim.openstreetmap.org/reverse?format=jsonv2&addressdetails=1&zoom=18&lat=${p.lat}&lon=${p.lng}`;
      const reply: HttpReply = await httpRequest(url, false, '', 'en');
      if (reply.code < 200 || reply.code >= 300) {
        throw new Error(`nominatim status ${reply.code}`);
      }
      const r: NominatimResult = parseNominatim(reply.body);
      p.address = r.address;
      if (p.source === 'dropped' && r.name.length > 0) {
        p.name = r.name;
      }
      return p;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'describe failed: %{public}s', JSON.stringify(e));
      return null;
    }
  }

  /** The last known location. */
  setUserLocation(lat: number, lng: number): void {
    this.userLat = lat;
    this.userLng = lng;
    this.hasLocation = true;
  }

  /** Whether a location is known. */
  hasUserLocation(): boolean {
    return this.hasLocation;
  }

  /** The location as a remembered Place with id my_location; null without one. */
  userLocationPlace(): Place | null {
    if (!this.hasLocation) {
      return null;
    }
    const p = new Place();
    p.id = 'my_location';
    p.name = Res.get('search_store_your_location');
    p.lat = this.userLat;
    p.lng = this.userLng;
    p.source = 'location';
    this.remember(p);
    return p;
  }

  /** Great-circle distance from the user's location; -1 without one. */
  distanceMeters(place: Place): number {
    if (!this.hasLocation) {
      return -1;
    }
    return haversine(this.userLat, this.userLng, place.lat, place.lng);
  }

  /** The name, the address on the next line, and https://www.openstreetmap.org/?mlat=<lat>&mlon=<lng>#map=18/<lat>/<lng> on the last. */
  shareText(place: Place): string {
    const lat = place.lat.toFixed(6);
    const lng = place.lng.toFixed(6);
    const lines: string[] = [place.name.length > 0 ? place.name : Res.get('search_store_dropped_pin')];
    if (place.address.length > 0) {
      lines.push(place.address);
    }
    lines.push(`https://www.openstreetmap.org/?mlat=${lat}&mlon=${lng}#map=18/${lat}/${lng}`);
    return lines.join('\n');
  }

  /** from, to, home, work, or empty: what Search picks a place for. */
  setPickTarget(target: string): void {
    this.target = target;
  }

  /** The current target; empty when Search finds a place to open. */
  pickTarget(): string {
    return this.target;
  }
}
