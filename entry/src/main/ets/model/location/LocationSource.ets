// Where the user is: real fixes from geoLocationManager, simulated fixes (Settings: Simulate my location) and the
// demo drive's replayed fixes. No ArkUI. Every gps or sim fix goes to SearchStore.setUserLocation.
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SearchStore } from '../SearchStore';
import { SettingsStore } from '../SettingsStore';

const TAG = 'VelaLocation';
const DOMAIN = 0x0000;
const PERMISSIONS: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];
const STALE_MS = 12000;

export type FixSource = 'gps' | 'sim' | 'replay';

export class Fix {
  lat: number = 0;
  lng: number = 0;
  accuracyM: number = 0;
  /** −1 when unknown. */
  speedMps: number = -1;
  /** −1 when unknown. */
  bearingDeg: number = -1;
  timeMs: number = 0;
  source: FixSource = 'gps';

  constructor(lat: number, lng: number, accuracyM: number, speedMps: number, bearingDeg: number, timeMs: number, source: FixSource) {
    this.lat = lat;
    this.lng = lng;
    this.accuracyM = accuracyM;
    this.speedMps = speedMps;
    this.bearingDeg = bearingDeg;
    this.timeMs = timeMs;
    this.source = source;
  }
}

export class LocationSource {
  private static instance: LocationSource | null = null;

  static getInstance(): LocationSource {
    if (LocationSource.instance === null) {
      LocationSource.instance = new LocationSource();
    }
    return LocationSource.instance;
  }

  private tokenId: number = 0;
  private listeners: ((fix: Fix) => void)[] = [];
  private last: Fix | null = null;
  private realCb: ((loc: geoLocationManager.Location) => void) | null = null;
  private running: boolean = false;
  private simulated: boolean = false;
  private simLat: number = 0;
  private simLng: number = 0;
  private simTimer: number = -1;
  private loggedSource: string = '';

  /** Restores the simulated location when the setting is on. Called by the entry ability after the stores. */
  async init(context: common.Context): Promise<void> {
    try {
      this.tokenId = context.applicationInfo.accessTokenId;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'token unknown: %{public}s', JSON.stringify(e));
    }
    const s = SettingsStore.getInstance().get();
    if (s.simLocation) {
      this.setSimulated(true, s.simLat, s.simLng);
    }
  }

  hasPermission(): boolean {
    try {
      const mgr = abilityAccessCtrl.createAtManager();
      for (let i = 0; i < PERMISSIONS.length; i++) {
        if (mgr.checkAccessTokenSync(this.tokenId, PERMISSIONS[i]) === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
          return true;
        }
      }
      return false;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'permission check failed: %{public}s', JSON.stringify(e));
      return false;
    }
  }

  async requestPermission(ctx: common.UIAbilityContext): Promise<boolean> {
    let granted = false;
    try {
      const result = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(ctx, PERMISSIONS);
      granted = result.authResults.indexOf(abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) >= 0;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'permission request failed: %{public}s', JSON.stringify(e));
    }
    hilog.info(DOMAIN, TAG, 'location permission %{public}s', granted ? 'granted' : 'denied');
    return granted;
  }

  /** Real fixes every few seconds (the map's dot). */
  startMap(): void {
    const req: geoLocationManager.LocationRequest = {
      priority: geoLocationManager.LocationRequestPriority.ACCURACY,
      timeInterval: 3,
      distanceInterval: 0,
    };
    this.begin(req);
  }

  /** Real fixes once a second with the navigation scenario. */
  startNavigation(): void {
    const req: geoLocationManager.LocationRequest = {
      scenario: geoLocationManager.LocationRequestScenario.NAVIGATION,
      timeInterval: 1,
      distanceInterval: 0,
    };
    this.begin(req);
  }

  private begin(req: geoLocationManager.LocationRequest): void {
    this.detach();
    this.loggedSource = '';
    this.running = true;
    if (this.simulated) {
      return;
    }
    const cb = (loc: geoLocationManager.Location): void => {
      if (this.simulated) {
        return;
      }
      const speed = loc.speed >= 0 ? loc.speed : -1;
      const dir = loc.direction >= 0 && loc.direction <= 360 ? loc.direction : -1;
      const t = loc.timeStamp > 0 ? loc.timeStamp : Date.now();
      this.emit(new Fix(loc.latitude, loc.longitude, loc.accuracy, speed, dir, t, 'gps'));
    };
    try {
      geoLocationManager.on('locationChange', req, cb);
      this.realCb = cb;
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'start failed: %{public}s', JSON.stringify(e));
    }
  }

  private detach(): void {
    const cb = this.realCb;
    if (cb !== null) {
      try {
        geoLocationManager.off('locationChange', cb);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'stop failed: %{public}s', JSON.stringify(e));
      }
      this.realCb = null;
    }
  }

  stop(): void {
    this.detach();
    this.running = false;
  }

  addListener(cb: (fix: Fix) => void): void {
    if (this.listeners.indexOf(cb) < 0) {
      this.listeners.push(cb);
    }
  }

  removeListener(cb: (fix: Fix) => void): void {
    const i = this.listeners.indexOf(cb);
    if (i >= 0) {
      this.listeners.splice(i, 1);
    }
  }

  lastFix(): Fix | null {
    return this.last;
  }

  /** True after 12 s without a fix (and with none yet). */
  isStale(): boolean {
    const f = this.last;
    return f === null || Date.now() - f.timeMs > STALE_MS;
  }

  /** On, a 1 s timer emits a fix at that point (accuracy 5, source sim); real fixes are ignored. Off, it stops. */
  setSimulated(on: boolean, lat: number, lng: number): void {
    if (this.simTimer >= 0) {
      clearInterval(this.simTimer);
      this.simTimer = -1;
    }
    this.simulated = on;
    this.loggedSource = '';
    if (!on) {
      return;
    }
    this.simLat = lat;
    this.simLng = lng;
    this.emit(this.simFix());
    this.simTimer = setInterval(() => {
      this.emit(this.simFix());
    }, 1000);
  }

  /** The fix a simulated location gives now. */
  private simFix(): Fix {
    return new Fix(this.simLat, this.simLng, 5, -1, -1, Date.now(), 'sim');
  }

  /** A fix of the demo drive: goes to the listeners, never taken as the user's location. */
  pushReplay(fix: Fix): void {
    const copy = new Fix(fix.lat, fix.lng, fix.accuracyM, fix.speedMps, fix.bearingDeg, fix.timeMs, 'replay');
    const ls = this.listeners.slice();
    for (let i = 0; i < ls.length; i++) {
      ls[i](copy);
    }
  }

  private emit(fix: Fix): void {
    this.last = fix;
    if (this.loggedSource !== fix.source) {
      this.loggedSource = fix.source;
      hilog.info(DOMAIN, TAG, 'location fix source=%{public}s', fix.source);
    }
    SearchStore.getInstance().setUserLocation(fix.lat, fix.lng);
    const ls = this.listeners.slice();
    for (let i = 0; i < ls.length; i++) {
      ls[i](fix);
    }
  }

  /** Whether real fixes are being asked for. */
  isRunning(): boolean {
    return this.running;
  }
}
