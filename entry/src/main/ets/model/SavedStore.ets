// The saved places, Home and Work, in preferences file vela_saved as JSON.
import { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { preferences } from '@kit.ArkData';
import { Place } from './Place';
import { SavedPlace, SavedPlaceData } from './SavedPlace';
import { SearchStore } from './SearchStore';
import { haversine, Res } from './Support';

const TAG = 'SavedStore';
const DOMAIN = 0x0000;

export class SavedStore {
  private static instance: SavedStore | null = null;

  static getInstance(): SavedStore {
    if (SavedStore.instance === null) {
      SavedStore.instance = new SavedStore();
    }
    return SavedStore.instance;
  }

  private prefs: preferences.Preferences | null = null;
  private opened: boolean = false;
  private items: SavedPlace[] = [];
  private homePlace: SavedPlace | null = null;
  private workPlace: SavedPlace | null = null;

  /** Opens what the store keeps (a database, a preferences file) and loads it. Awaited once by the entry ability; a second call does nothing. */
  async init(context: common.Context): Promise<void> {
    if (this.opened) {
      return;
    }
    try {
      Res.init(context);
      const prefs = preferences.getPreferencesSync(context, { name: 'vela_saved' });
      this.items = SavedStore.readList(prefs.getSync('saved', '[]') as string);
      this.homePlace = SavedStore.readOne(prefs.getSync('home', '') as string);
      this.workPlace = SavedStore.readOne(prefs.getSync('work', '') as string);
      this.prefs = prefs;
      this.opened = true;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'init failed: %{public}s', JSON.stringify(e));
    }
  }

  private static readList(raw: string): SavedPlace[] {
    try {
      const parsed: Object = JSON.parse(raw) as Object;
      return Array.isArray(parsed) ? (parsed as SavedPlaceData[]).map((d: SavedPlaceData) => SavedPlace.fromJSON(d)) : [];
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'damaged list ignored: %{public}s', JSON.stringify(e));
      return [];
    }
  }

  private static readOne(raw: string): SavedPlace | null {
    if (raw.length === 0) {
      return null;
    }
    try {
      return SavedPlace.fromJSON(JSON.parse(raw) as SavedPlaceData);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'damaged place ignored: %{public}s', JSON.stringify(e));
      return null;
    }
  }

  private requirePrefs(): preferences.Preferences {
    const p = this.prefs;
    if (p === null) {
      throw new Error('SavedStore is not open');
    }
    return p;
  }

  private async writeList(next: SavedPlace[]): Promise<void> {
    try {
      const p = this.requirePrefs();
      p.putSync('saved', JSON.stringify(next));
      await p.flush();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'save failed: %{public}s', JSON.stringify(e));
      throw e as Error;
    }
  }

  private async writeOne(key: string, value: SavedPlace | null): Promise<void> {
    try {
      const p = this.requirePrefs();
      if (value === null) {
        p.deleteSync(key);
      } else {
        p.putSync(key, JSON.stringify(value));
      }
      await p.flush();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'save failed: %{public}s', JSON.stringify(e));
      throw e as Error;
    }
  }

  private matches(s: SavedPlace, place: Place): boolean {
    return s.name === place.name && haversine(s.lat, s.lng, place.lat, place.lng) <= 30;
  }

  private static from(place: Place, id: string, at: number): SavedPlace {
    const s = new SavedPlace();
    s.id = id;
    s.name = place.name;
    s.category = place.category;
    s.lat = place.lat;
    s.lng = place.lng;
    s.address = place.address;
    s.savedAt = at;
    return s;
  }

  /** The saved places, newest savedAt first. */
  list(): SavedPlace[] {
    return this.items.slice().sort((a: SavedPlace, b: SavedPlace) => b.savedAt - a.savedAt);
  }

  /** True when a saved place has the same name and lies within 30 m of it. */
  isSaved(place: Place): boolean {
    return this.items.some((s: SavedPlace) => this.matches(s, place));
  }

  /** Saves the place (id 's' + timestamp, savedAt now) when not saved, else removes the matching one; returns whether it is saved now. */
  async toggleSave(place: Place): Promise<boolean> {
    this.requirePrefs();
    if (this.isSaved(place)) {
      const next = this.items.filter((s: SavedPlace) => !this.matches(s, place));
      await this.writeList(next);
      this.items = next;
      return false;
    }
    let now = Date.now();
    const newest = this.items.reduce((m: number, s: SavedPlace) => Math.max(m, s.savedAt), 0);
    if (now <= newest) {
      now = newest + 1;
    }
    const next = this.items.slice();
    next.push(SavedStore.from(place, `s${now}`, now));
    await this.writeList(next);
    this.items = next;
    return true;
  }

  /** Removes the saved place with this id; an unknown id does nothing. */
  async remove(id: string): Promise<void> {
    this.requirePrefs();
    if (!this.items.some((s: SavedPlace) => s.id === id)) {
      return;
    }
    const next = this.items.filter((s: SavedPlace) => s.id !== id);
    await this.writeList(next);
    this.items = next;
  }

  /** Home, or null when unset. */
  home(): SavedPlace | null {
    return this.homePlace;
  }

  /** Work, or null when unset. */
  work(): SavedPlace | null {
    return this.workPlace;
  }

  /** Stores the place as Home (id home). */
  async setHome(place: Place): Promise<void> {
    this.requirePrefs();
    const s = SavedStore.from(place, 'home', Date.now());
    await this.writeOne('home', s);
    this.homePlace = s;
  }

  /** Stores the place as Work (id work). */
  async setWork(place: Place): Promise<void> {
    this.requirePrefs();
    const s = SavedStore.from(place, 'work', Date.now());
    await this.writeOne('work', s);
    this.workPlace = s;
  }

  /** Unsets Home. */
  async clearHome(): Promise<void> {
    this.requirePrefs();
    await this.writeOne('home', null);
    this.homePlace = null;
  }

  /** Unsets Work. */
  async clearWork(): Promise<void> {
    this.requirePrefs();
    await this.writeOne('work', null);
    this.workPlace = null;
  }

  /** A Place with the saved place's fields and source saved, registered in SearchStore (remember) so Place can be pushed with its id. */
  toPlace(saved: SavedPlace): Place {
    const p = new Place();
    p.id = saved.id;
    p.name = saved.name;
    p.category = saved.category;
    p.lat = saved.lat;
    p.lng = saved.lng;
    p.address = saved.address;
    p.source = 'saved';
    SearchStore.getInstance().remember(p);
    return p;
  }
}
