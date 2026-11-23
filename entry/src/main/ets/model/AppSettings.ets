// Entity "AppSettings" from the AppSpec (persistence: preferences). Generated shape; the data work item may extend it,
// keeping AppSettingsData, toJSON and fromJSON in step with the fields.

/** AppSettings as plain data: what goes to storage and comes back from it. */
export interface AppSettingsData {
  theme: string;
  units: string;
  mapLook: string;
  buildings3d: boolean;
  keepNorthUp: boolean;
  startView: string;
  avoidTolls: boolean;
  avoidHighways: boolean;
  avoidFerries: boolean;
  bikeSafe: boolean;
  categoryChips: string;
}

@ObservedV2
export class AppSettings {
  @Trace theme: string = 'system';
  @Trace units: string = 'auto';
  @Trace mapLook: string = 'vela';
  @Trace buildings3d: boolean = true;
  @Trace keepNorthUp: boolean = false;
  @Trace startView: string = 'last';
  @Trace avoidTolls: boolean = false;
  @Trace avoidHighways: boolean = false;
  @Trace avoidFerries: boolean = false;
  @Trace bikeSafe: boolean = true;
  @Trace categoryChips: string = 'row';

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): AppSettingsData {
    return {
      theme: this.theme,
      units: this.units,
      mapLook: this.mapLook,
      buildings3d: this.buildings3d,
      keepNorthUp: this.keepNorthUp,
      startView: this.startView,
      avoidTolls: this.avoidTolls,
      avoidHighways: this.avoidHighways,
      avoidFerries: this.avoidFerries,
      bikeSafe: this.bikeSafe,
      categoryChips: this.categoryChips,
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as AppSettingsData[]).map((d: AppSettingsData) => AppSettings.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: AppSettingsData): AppSettings {
    const item = new AppSettings();
    if (d.theme !== undefined) {
      item.theme = d.theme;
    }
    if (d.units !== undefined) {
      item.units = d.units;
    }
    if (d.mapLook !== undefined) {
      item.mapLook = d.mapLook;
    }
    if (d.buildings3d !== undefined) {
      item.buildings3d = d.buildings3d;
    }
    if (d.keepNorthUp !== undefined) {
      item.keepNorthUp = d.keepNorthUp;
    }
    if (d.startView !== undefined) {
      item.startView = d.startView;
    }
    if (d.avoidTolls !== undefined) {
      item.avoidTolls = d.avoidTolls;
    }
    if (d.avoidHighways !== undefined) {
      item.avoidHighways = d.avoidHighways;
    }
    if (d.avoidFerries !== undefined) {
      item.avoidFerries = d.avoidFerries;
    }
    if (d.bikeSafe !== undefined) {
      item.bikeSafe = d.bikeSafe;
    }
    if (d.categoryChips !== undefined) {
      item.categoryChips = d.categoryChips;
    }
    return item;
  }
}
