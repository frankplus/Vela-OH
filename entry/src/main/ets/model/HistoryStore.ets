// The recent searches and the recent places, at most 8 each, newest first, in preferences file vela_history.
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { preferences } from '@kit.ArkData';
import { Place } from './Place';
import { RecentPlace, RecentPlaceData } from './RecentPlace';
import { RecentSearch, RecentSearchData } from './RecentSearch';
import { SearchStore } from './SearchStore';
import { haversine, Res } from './Support';

const TAG = 'HistoryStore';
const DOMAIN = 0x0000;
const MAX = 8;

export class HistoryStore {
  private static instance: HistoryStore | null = null;

  static getInstance(): HistoryStore {
    if (HistoryStore.instance === null) {
      HistoryStore.instance = new HistoryStore();
    }
    return HistoryStore.instance;
  }

  private prefs: preferences.Preferences | null = null;
  private opened: boolean = false;
  private searches: RecentSearch[] = [];
  private places: RecentPlace[] = [];

  /** Opens what the store keeps (a database, a preferences file) and loads it. Awaited once by the entry ability; a second call does nothing. */
  async init(context: common.Context): Promise<void> {
    if (this.opened) {
      return;
    }
    try {
      Res.init(context);
      const prefs = preferences.getPreferencesSync(context, { name: 'vela_history' });
      this.searches = HistoryStore.readSearches(prefs.getSync('searches', '[]') as string);
      this.places = HistoryStore.readPlaces(prefs.getSync('places', '[]') as string);
      this.prefs = prefs;
      this.opened = true;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'init failed: %{public}s', JSON.stringify(e));
    }
  }

  private static readSearches(raw: string): RecentSearch[] {
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      return Array.isArray(parsed) ? (parsed as RecentSearchData[]).map((d: RecentSearchData) => RecentSearch.fromJSON(d)) : [];
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'damaged searches ignored: %{public}s', JSON.stringify(e));
      return [];
    }
  }

  private static readPlaces(raw: string): RecentPlace[] {
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      return Array.isArray(parsed) ? (parsed as RecentPlaceData[]).map((d: RecentPlaceData) => RecentPlace.fromJSON(d)) : [];
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'damaged places ignored: %{public}s', JSON.stringify(e));
      return [];
    }
  }

  private requirePrefs(): preferences.Preferences {
    const p = this.prefs;
    if (p === null) {
      throw new Error('HistoryStore is not open');
    }
    return p;
  }

  private async write(searches: RecentSearch[], places: RecentPlace[]): Promise<void> {
    try {
      const p = this.requirePrefs();
      p.putSync('searches', JSON.stringify(searches));
      p.putSync('places', JSON.stringify(places));
      await p.flush();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'save failed: %{public}s', JSON.stringify(e));
      throw e as Error;
    }
  }

  /** Newest first, at most 8. */
  recentSearches(): RecentSearch[] {
    return this.searches.slice();
  }

  /** Trims the text; ignores an empty one; a repeat (case-insensitive) is moved to the top with the new time; the list is cut to 8. */
  async addSearch(text: string): Promise<void> {
    this.requirePrefs();
    const t = text.trim();
    if (t.length === 0) {
      return;
    }
    const low = t.toLowerCase();
    const s = new RecentSearch();
    s.text = t;
    s.at = Date.now();
    const next: RecentSearch[] = [s];
    for (const old of this.searches) {
      if (old.text.toLowerCase() !== low) {
        next.push(old);
      }
    }
    const cut = next.slice(0, MAX);
    await this.write(cut, this.places);
    this.searches = cut;
  }

  /** Removes that search. */
  async removeSearch(text: string): Promise<void> {
    this.requirePrefs();
    const next = this.searches.filter((s: RecentSearch) => s.text !== text);
    await this.write(next, this.places);
    this.searches = next;
  }

  /** Newest first, at most 8. */
  recentPlaces(): RecentPlace[] {
    return this.places.slice();
  }

  /** Adds the place at the top; a place with the same name within 30 m is moved to the top instead; cut to 8. A dropped pin is added only once it has an address. */
  async addPlace(place: Place): Promise<void> {
    this.requirePrefs();
    const dropped = place.source === 'dropped' || place.id === 'dropped';
    if (dropped && place.address.length === 0) {
      return;
    }
    const now = Date.now();
    const r = new RecentPlace();
    r.id = dropped ? `d${now}` : place.id;
    r.name = place.name;
    r.category = place.category;
    r.lat = place.lat;
    r.lng = place.lng;
    r.address = place.address;
    r.at = now;
    const next: RecentPlace[] = [r];
    for (const old of this.places) {
      const same = old.name === place.name && haversine(old.lat, old.lng, place.lat, place.lng) <= 30;
      if (!same) {
        next.push(old);
      }
    }
    const cut = next.slice(0, MAX);
    await this.write(this.searches, cut);
    this.places = cut;
  }

  /** Removes that recent place. */
  async removePlace(id: string): Promise<void> {
    this.requirePrefs();
    const next = this.places.filter((p: RecentPlace) => p.id !== id);
    await this.write(this.searches, next);
    this.places = next;
  }

  /** Empties the recent searches. */
  async clearSearches(): Promise<void> {
    this.requirePrefs();
    await this.write([], this.places);
    this.searches = [];
  }

  /** Empties the recent searches and the recent places (Settings, Clear history). */
  async clearAll(): Promise<void> {
    this.requirePrefs();
    await this.write([], []);
    this.searches = [];
    this.places = [];
  }

  /** A Place with its fields and source recent, registered in SearchStore (remember). */
  toPlace(recent: RecentPlace): Place {
    const p = new Place();
    p.id = recent.id;
    p.name = recent.name;
    p.category = recent.category;
    p.lat = recent.lat;
    p.lng = recent.lng;
    p.address = recent.address;
    p.source = 'recent';
    SearchStore.getInstance().remember(p);
    return p;
  }
}
