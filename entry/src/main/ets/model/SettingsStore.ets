// Settings (AppSettings) and the map's last camera (CameraMemory) in preferences file vela_settings; Vela's Format.kt.
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { preferences } from '@kit.ArkData';
import { i18n } from '@kit.LocalizationKit';
import { AppSettings, AppSettingsData } from './AppSettings';
import { CameraMemory, CameraMemoryData } from './CameraMemory';
import { Res } from './Support';

const TAG = 'SettingsStore';
const DOMAIN = 0x0000;

export class SettingsStore {
  private static instance: SettingsStore | null = null;

  static getInstance(): SettingsStore {
    if (SettingsStore.instance === null) {
      SettingsStore.instance = new SettingsStore();
    }
    return SettingsStore.instance;
  }

  private prefs: preferences.Preferences | null = null;
  private context: common.Context | null = null;
  private opened: boolean = false;
  private settings: AppSettings = new AppSettings();
  private camera: CameraMemory = new CameraMemory();
  private lastCameraWrite: number = 0;
  private cameraTimer: number = -1;

  /** Opens what the store keeps (a database, a preferences file) and loads it. Awaited once by the entry ability; a second call does nothing. */
  async init(context: common.Context): Promise<void> {
    if (this.opened) {
      return;
    }
    try {
      Res.init(context);
      this.context = context;
      const prefs = preferences.getPreferencesSync(context, { name: 'vela_settings' });
      const rawSettings = prefs.getSync('settings', '') as string;
      if (rawSettings.length > 0) {
        try {
          this.settings = AppSettings.fromJSON(JSON.parse(rawSettings) as AppSettingsData);
        } catch (e) {
          hilog.error(DOMAIN, TAG, 'damaged settings ignored: %{public}s', JSON.stringify(e));
        }
      }
      const rawCamera = prefs.getSync('camera', '') as string;
      if (rawCamera.length > 0) {
        try {
          this.camera = CameraMemory.fromJSON(JSON.parse(rawCamera) as CameraMemoryData);
        } catch (e) {
          hilog.error(DOMAIN, TAG, 'damaged camera ignored: %{public}s', JSON.stringify(e));
        }
      }
      this.prefs = prefs;
      this.opened = true;
      if (this.settings.theme !== 'system') {
        this.applyTheme();
      }
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'init failed: %{public}s', JSON.stringify(e));
    }
  }

  private requirePrefs(): preferences.Preferences {
    const p = this.prefs;
    if (p === null) {
      throw new Error('SettingsStore is not open');
    }
    return p;
  }

  private async persist(): Promise<void> {
    try {
      const p = this.requirePrefs();
      p.putSync('settings', JSON.stringify(this.settings));
      await p.flush();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'save failed: %{public}s', JSON.stringify(e));
      throw e as Error;
    }
  }

  private async persistCamera(): Promise<void> {
    try {
      const p = this.requirePrefs();
      p.putSync('camera', JSON.stringify(this.camera));
      await p.flush();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'camera save failed: %{public}s', JSON.stringify(e));
      throw e as Error;
    }
  }

  private applyTheme(): void {
    const ctx = this.context;
    if (ctx === null) {
      return;
    }
    let mode: ConfigurationConstant.ColorMode = ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    if (this.settings.theme === 'dark') {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    } else if (this.settings.theme === 'light') {
      mode = ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
    }
    try {
      ctx.getApplicationContext().setColorMode(mode);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'setColorMode failed: %{public}s', JSON.stringify(e));
    }
  }

  /** The one observed AppSettings instance (an @ObservedV2 class with @Trace fields), loaded in init; screens read it and @Monitor its fields. */
  get(): AppSettings {
    return this.settings;
  }

  /** theme is system, light or dark; stores it and sets the application's colour mode (ApplicationContext.setColorMode: COLOR_MODE_NOT_SET, LIGHT or DARK) so the app turns at once; the Map screen re-applies the map look from its monitor. */
  async setTheme(theme: string): Promise<void> {
    this.requirePrefs();
    this.settings.theme = theme;
    this.applyTheme();
    await this.persist();
  }

  /** units is metric or imperial (auto only as the stored default); stores it. */
  async setUnits(units: string): Promise<void> {
    this.requirePrefs();
    this.settings.units = units;
    await this.persist();
  }

  /** look is vela, bright, positron, fiord or black; stores it. */
  async setMapLook(look: string): Promise<void> {
    this.requirePrefs();
    this.settings.mapLook = look;
    await this.persist();
  }

  /** Stores it. */
  async setBuildings3d(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.buildings3d = on;
    await this.persist();
  }

  /** Stores it. */
  async setKeepNorthUp(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.keepNorthUp = on;
    await this.persist();
  }

  /** view is here or last; stores it. */
  async setStartView(view: string): Promise<void> {
    this.requirePrefs();
    this.settings.startView = view;
    await this.persist();
  }

  /** Stores it; DirectionsStore must be told (invalidate) by the caller when a trip is open. */
  async setAvoidTolls(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.avoidTolls = on;
    await this.persist();
  }

  /** Stores it. */
  async setAvoidHighways(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.avoidHighways = on;
    await this.persist();
  }

  /** Stores it. */
  async setAvoidFerries(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.avoidFerries = on;
    await this.persist();
  }

  /** Stores it. */
  async setBikeSafe(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.bikeSafe = on;
    await this.persist();
  }

  /** mode is row or hidden; stores it. */
  async setCategoryChips(mode: string): Promise<void> {
    this.requirePrefs();
    this.settings.categoryChips = mode;
    await this.persist();
  }

  /** Stores it. */
  async setKeepScreenOn(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.keepScreenOn = on;
    await this.persist();
  }

  /** Stores it. */
  async setConfirmEndNav(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.confirmEndNav = on;
    await this.persist();
  }

  /** Stores it. */
  async setVibrateOnTurns(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.vibrateOnTurns = on;
    await this.persist();
  }

  /** Stores it. */
  async setShowSpeed(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.showSpeed = on;
    await this.persist();
  }

  /** Stores it. */
  async setDemoDrive(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.demoDrive = on;
    await this.persist();
  }

  /** n is 1, 4 or 10; any other value is refused and the setting stays as it was. */
  async setDemoSpeed(n: number): Promise<void> {
    this.requirePrefs();
    if (n !== 1 && n !== 4 && n !== 10) {
      hilog.warn(DOMAIN, TAG, 'demo speed refused');
      return;
    }
    this.settings.demoSpeed = n;
    await this.persist();
  }

  /** Stores whether the location is simulated and where. LocationSource.setSimulated follows it (the Settings screen calls both). */
  async setSimLocation(on: boolean, lat: number, lng: number): Promise<void> {
    this.requirePrefs();
    this.settings.simLocation = on;
    this.settings.simLat = lat;
    this.settings.simLng = lng;
    await this.persist();
  }

  /** Stores it. */
  async setNavMuted(on: boolean): Promise<void> {
    this.requirePrefs();
    this.settings.navMuted = on;
    await this.persist();
  }

  /** 1×, 4× or 10×. */
  demoSpeedName(n: number): string {
    return Res.get('model_demo_speed', n);
  }

  /** A speed in m/s, rounded, in mph or km/h by useImperial (13.4 m/s: 30 mph or 48 km/h). */
  formatSpeed(mps: number): string {
    if (this.useImperial()) {
      return Res.get('model_fmt_mph', Math.round(mps * 2.236936));
    }
    return Res.get('model_fmt_kmh', Math.round(mps * 3.6));
  }

  /** The local time of an epoch in the system's 12- or 24-hour format: 12:26 PM or 12:26. */
  formatClock(epochMs: number): string {
    const d = new Date(epochMs);
    const h = d.getHours();
    const mm = d.getMinutes() < 10 ? `0${d.getMinutes()}` : `${d.getMinutes()}`;
    let is24 = false;
    try {
      is24 = i18n.System.is24HourClock();
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'clock format unknown: %{public}s', JSON.stringify(e));
    }
    if (is24) {
      return Res.get('model_fmt_clock24', h < 10 ? `0${h}` : `${h}`, mm);
    }
    const h12 = h % 12 === 0 ? 12 : h % 12;
    return Res.get('model_fmt_clock12', `${h12}`, mm, Res.get(h < 12 ? 'model_am' : 'model_pm'));
  }

  /** theme dark: true; light: false; system: systemDark. */
  isDark(systemDark: boolean): boolean {
    if (this.settings.theme === 'dark') {
      return true;
    }
    if (this.settings.theme === 'light') {
      return false;
    }
    return systemDark;
  }

  /** units imperial: true; metric: false; auto: true when the phone's region (i18n System.getSystemRegion) is US, GB, LR or MM. */
  useImperial(): boolean {
    if (this.settings.units === 'imperial') {
      return true;
    }
    if (this.settings.units === 'metric') {
      return false;
    }
    try {
      const region = i18n.System.getSystemRegion();
      return region === 'US' || region === 'GB' || region === 'LR' || region === 'MM';
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'region unknown: %{public}s', JSON.stringify(e));
      return false;
    }
  }

  /** As Format.kt: metric under 1000 m in whole metres rounded as Format.kt does (350 m), else kilometres with one decimal (1.2 km); imperial: feet in 10 ft steps under 100 ft and never 0 ft (minimum 10 ft), in 50 ft steps under 1000 ft, else miles with one decimal (0.4 mi). */
  formatDistance(meters: number): string {
    if (this.useImperial()) {
      const feet = meters * 3.28084;
      if (feet < 1000) {
        const n = feet < 100 ? Math.max(10, Math.round(feet / 10) * 10) : Math.round(feet / 50) * 50;
        return Res.get('settings_fmt_ft', n);
      }
      return Res.get('settings_fmt_mi', (meters / 1609.344).toFixed(1));
    }
    if (meters < 1000) {
      return Res.get('settings_fmt_m', Math.round(meters));
    }
    return Res.get('settings_fmt_km', (meters / 1000).toFixed(1));
  }

  /** Under 60 s: <1 min; under an hour: 12 min (rounded minutes); else 1 h 5 min. */
  formatDuration(seconds: number): string {
    const totalMin = Math.round(seconds / 60);
    const h = Math.floor(totalMin / 60);
    const m = totalMin % 60;
    if (totalMin < 1) {
      return Res.get('settings_fmt_lt_min');
    }
    if (totalMin < 60) {
      return Res.get('settings_fmt_min', totalMin);
    }
    return m === 0 ? Res.get('settings_fmt_h', h) : Res.get('settings_fmt_h_min', h, m);
  }

  /** Follow system, Light or Dark. */
  themeName(theme: string): Resource {
    if (theme === 'dark') {
      return $r('app.string.settings_theme_dark');
    }
    if (theme === 'light') {
      return $r('app.string.settings_theme_light');
    }
    return $r('app.string.settings_theme_system');
  }

  /** Imperial (miles, feet) when useImperial(), else Metric (kilometers, meters). */
  unitsName(): Resource {
    return this.useImperial() ? $r('app.string.settings_units_imperial') : $r('app.string.settings_units_metric');
  }

  /** Vela, Bright, Positron, Fiord or Black. */
  lookName(look: string): Resource {
    if (look === 'bright') {
      return $r('app.string.settings_look_bright');
    }
    if (look === 'positron') {
      return $r('app.string.settings_look_positron');
    }
    if (look === 'fiord') {
      return $r('app.string.settings_look_fiord');
    }
    if (look === 'black') {
      return $r('app.string.settings_look_black');
    }
    return $r('app.string.settings_look_vela');
  }

  /** Where I am or Where I left the map. */
  startViewName(view: string): Resource {
    return view === 'here' ? $r('app.string.settings_start_here') : $r('app.string.settings_start_last');
  }

  /** Row or Hidden. */
  chipsName(mode: string): Resource {
    return mode === 'hidden' ? $r('app.string.settings_chips_hidden') : $r('app.string.settings_chips_row');
  }

  /** The camera saved last; on a fresh install lat 20, lng 0, zoom 1.5, saved false. */
  lastCamera(): CameraMemory {
    return this.camera;
  }

  /** Stores the camera with saved true; at most once a second (later calls within a second write the newest values when the second ends). */
  async saveCamera(lat: number, lng: number, zoom: number): Promise<void> {
    this.requirePrefs();
    this.camera.lat = lat;
    this.camera.lng = lng;
    this.camera.zoom = zoom;
    this.camera.saved = true;
    const now = Date.now();
    const since = now - this.lastCameraWrite;
    if (since >= 1000) {
      this.lastCameraWrite = now;
      await this.persistCamera();
      return;
    }
    if (this.cameraTimer < 0) {
      this.cameraTimer = setTimeout(() => {
        this.cameraTimer = -1;
        this.lastCameraWrite = Date.now();
        this.persistCamera().catch(() => {
          hilog.error(DOMAIN, TAG, 'deferred camera save failed');
        });
      }, 1000 - since);
    }
  }
}
