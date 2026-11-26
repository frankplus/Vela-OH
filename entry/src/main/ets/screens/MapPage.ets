// Screen "Map": the full-size map with the search pill, category chips, layer, compass and locate buttons,
// the scale bar and the credit over it.
import { common } from '@kit.AbilityKit';
import { uiObserver } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { ConfirmDialog, Icons } from '../kit/Kit';
import { MapView } from '../map/MapView';
import { CameraState, GeoPoint, MapFeature, MapListener, MapTap, VelaMap } from '../map/VelaMap';
import { Fix, LocationSource } from '../model/location/LocationSource';
import { MapLook } from '../map/MapStyle';
import { AppSettings } from '../model/AppSettings';
import { Place } from '../model/Place';
import { SettingsStore } from '../model/SettingsStore';
import { SearchStore } from '../model/SearchStore';
import { HomeShown } from '../common/BackBridge';
import { CategoryChip, RoundMapButton, ScaleBarView } from '../components/map/MapParts';

const TAG = 'MapPage';
const METRIC_STEPS: number[] = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000, 50000, 100000,
  200000, 500000, 1000000, 2000000, 5000000];
const FEET_STEPS: number[] = [10, 20, 50, 100, 200, 500, 1000, 2000, 5000];
const MILE_STEPS: number[] = [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000];
const FEET_PER_METER = 3.28084;
const METERS_PER_MILE = 1609.344;
const MAX_BAR_VP = 100;

@ComponentV2
export struct MapPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local settings: AppSettings = SettingsStore.getInstance().get();
  @Local systemDark: boolean = false;
  @Local bearing: number = 0;
  @Local tilt: number = 0;
  @Local scaleLabel: ResourceStr = '';
  @Local scaleWidth: number = 60;
  private store: SettingsStore = SettingsStore.getInstance();
  private search: SearchStore = SearchStore.getInstance();
  private velaMap: VelaMap = VelaMap.shared();
  @Local panelOpen: boolean = false;
  @Local locationOff: boolean = false;
  private navOpen: boolean = false;
  private staleTimer: number = -1;
  private following: boolean = false;
  private pending: string = 'none';
  private locSource: LocationSource = LocationSource.getInstance();
  private switchCb: (info: uiObserver.NavDestinationSwitchInfo) => void =
    (info: uiObserver.NavDestinationSwitchInfo) => { this.onSwitch(info); };
  private fixCb: (fix: Fix) => void = (fix: Fix) => { this.onFix(fix); };
  private listener: MapListener = {
    onUserGesture: (kind: string) => {
      if (kind === 'pan') {
        this.following = false;
      }
    },
    onTap: (tap: MapTap) => { this.onMapTap(tap); },
    onLongPress: (tap: MapTap) => { this.onMapLongPress(tap); },
    onCameraIdle: (camera: CameraState) => { this.onIdle(camera); }
  };

  private envCallbackId: number = -1;

  aboutToAppear(): void {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.systemDark = ctx.config.colorMode === 0;
    this.envCallbackId = ctx.getApplicationContext().on('environment', {
      onConfigurationUpdated: (config) => {
        this.systemDark = config.colorMode === 0;
      },
      onMemoryLevel: () => {}
    });
    const camera = this.store.lastCamera();
    if (camera.saved) {
      this.velaMap.jumpTo({ lat: camera.lat, lng: camera.lng }, camera.zoom);
    }
    this.applySettings();
    this.getUIContext().getUIObserver().on('navDestinationSwitch', this.switchCb);
    this.staleTimer = setInterval(() => { this.pushDot(); }, 4000);
    this.locSource.addListener(this.fixCb);
    this.velaMap.addListener(this.listener);
    this.onIdle(this.velaMap.camera);
    HomeShown.set(() => { this.applySettings(); this.updateScale(); });
    if (this.settings.startView === 'here') {
      this.openAtMe();
    }
  }

  private onSwitch(info: uiObserver.NavDestinationSwitchInfo): void {
    const to: uiObserver.NavDestinationInfo | NavBar = info.to;
    let name = '';
    if (typeof to !== 'string') {
      const n: ResourceStr = to.name;
      if (typeof n === 'string') {
        name = n;
      }
    }
    this.navOpen = name === 'Navigation';
    this.panelOpen = name === 'Results' || name === 'Place' || name === 'Directions' || name === 'Steps' ||
      name === 'Layers' || name === 'Navigation';
  }

  /** The dot follows every fix; Navigation draws its own while it is open. */
  private onFix(fix: Fix): void {
    if (this.navOpen || fix.source === 'replay') {
      return;
    }
    this.velaMap.setUserLocation({ lat: fix.lat, lng: fix.lng }, fix.accuracyM, this.locSource.isStale());
    const point: GeoPoint = { lat: fix.lat, lng: fix.lng };
    if (this.pending === 'fly') {
      this.pending = 'none';
      this.following = true;
      this.velaMap.flyTo(point, 16);
    } else if (this.pending === 'jump') {
      this.pending = 'none';
      this.velaMap.jumpTo(point, 15);
    } else if (this.following) {
      this.velaMap.flyTo(point);
    }
  }

  private pushDot(): void {
    const fix = this.locSource.lastFix();
    if (fix === null || this.navOpen) {
      return;
    }
    this.velaMap.setUserLocation({ lat: fix.lat, lng: fix.lng }, fix.accuracyM, this.locSource.isStale());
  }

  aboutToDisappear(): void {
    if (this.envCallbackId >= 0) {
      const appCtx = (this.getUIContext().getHostContext() as common.UIAbilityContext).getApplicationContext();
      appCtx.off('environment', this.envCallbackId);
      this.envCallbackId = -1;
    }
    this.getUIContext().getUIObserver().off('navDestinationSwitch', this.switchCb);
    this.locSource.removeListener(this.fixCb);
    if (this.staleTimer >= 0) {
      clearInterval(this.staleTimer);
      this.staleTimer = -1;
    }
    this.velaMap.removeListener(this.listener);
    HomeShown.set(null);
  }

  @Monitor('settings.mapLook', 'settings.theme', 'systemDark')
  onLookChanged(): void {
    this.applyLook();
  }

  @Monitor('settings.buildings3d')
  onBuildingsChanged(): void {
    this.velaMap.set3dBuildings(this.settings.buildings3d);
  }

  @Monitor('settings.keepNorthUp')
  onRotateChanged(): void {
    this.applySettings();
  }

  @Monitor('settings.units')
  onUnitsChanged(): void {
    this.updateScale();
  }

  private applyLook(): void {
    const dark = this.store.isDark(this.systemDark);
    this.velaMap.setLook(this.settings.mapLook as MapLook, dark);
  }

  private mapLabel(): string {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    return ctx.resourceManager.getStringByNameSync('title_Map');
  }

  private applySettings(): void {
    this.applyLook();
    this.velaMap.set3dBuildings(this.settings.buildings3d);
    this.velaMap.setRotateEnabled(!this.settings.keepNorthUp);
    if (this.settings.keepNorthUp) {
      this.velaMap.resetNorth();
    }
  }

  private onIdle(camera: CameraState): void {
    this.bearing = camera.bearing;
    this.tilt = camera.pitch;
    this.updateScale();
    this.store.saveCamera(camera.lat, camera.lng, camera.zoom).catch((e: Error) => {
      hilog.warn(0x0000, TAG, 'camera not saved: %{public}s', e.message);
      this.toast($r('app.string.map_camera_not_saved'));
    });
  }

  private updateScale(): void {
    const mpv = this.velaMap.metersPerVp();
    if (!(mpv > 0)) {
      return;
    }
    const maxMeters = mpv * MAX_BAR_VP;
    if (this.store.useImperial()) {
      const maxFeet = maxMeters * FEET_PER_METER;
      if (maxFeet < 5280) {
        const feet = this.pickStep(FEET_STEPS, maxFeet);
        this.scaleLabel = $r('app.string.map_scale_ft', String(feet));
        this.scaleWidth = Math.max(8, feet / FEET_PER_METER / mpv);
      } else {
        const miles = this.pickStep(MILE_STEPS, maxMeters / METERS_PER_MILE);
        this.scaleLabel = $r('app.string.map_scale_mi', String(miles));
        this.scaleWidth = Math.max(8, miles * METERS_PER_MILE / mpv);
      }
    } else if (maxMeters < 1000) {
      const meters = this.pickStep(METRIC_STEPS, maxMeters);
      this.scaleLabel = $r('app.string.map_scale_m', String(meters));
      this.scaleWidth = Math.max(8, meters / mpv);
    } else {
      const km = this.pickStep(METRIC_STEPS, maxMeters / 1000);
      this.scaleLabel = $r('app.string.map_scale_km', String(km));
      this.scaleWidth = Math.max(8, km * 1000 / mpv);
    }
  }

  private pickStep(steps: number[], max: number): number {
    let best = steps[0];
    for (const s of steps) {
      if (s <= max) {
        best = s;
      }
    }
    return best;
  }

  private onMapTap(tap: MapTap): void {
    const feature: MapFeature | null = tap.feature;
    if (feature === null) {
      return;
    }
    if (feature.source === 'pin') {
      const place = this.search.place(feature.id);
      if (place !== null) {
        this.pathStack.pushPathByName('Place', place.id);
      }
      return;
    }
    const place: Place = this.search.fromMapFeature(feature.name, feature.category, feature.lat, feature.lng);
    this.pathStack.pushPathByName('Place', place.id);
  }

  private onMapLongPress(tap: MapTap): void {
    const place: Place = this.search.dropPin(tap.lat, tap.lng);
    this.pathStack.pushPathByName('Place', place.id);
  }

  private toast(message: Resource): void {
    this.getUIContext().getPromptAction().showToast({ message: message });
  }

  /** Where the map opens, Where I am: no permission is asked at launch; a granted one or a simulation is used. */
  private openAtMe(): void {
    if (this.settings.simLocation || this.locSource.hasPermission()) {
      this.pending = 'jump';
      this.startFixes();
    }
  }

  private startFixes(): void {
    if (!this.settings.simLocation && !this.locSource.isRunning()) {
      this.locSource.startMap();
    }
    const last = this.locSource.lastFix();
    if (last !== null) {
      this.onFix(last);
    }
  }

  private async locate(): Promise<void> {
    if (!this.settings.simLocation && !this.locSource.hasPermission()) {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      if (!(await this.locSource.requestPermission(ctx))) {
        this.locationOff = true;
        return;
      }
    }
    this.pending = 'fly';
    this.startFixes();
  }

  // The map is a sibling of the page's controls, not under the page marker: the controls float over it, and the
  // marker's full-size Stack lets every touch outside them through to the map.
  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      MapView({ label: this.mapLabel() })

      Stack({ alignContent: Alignment.TopStart }) {
      if (!this.panelOpen) {
      Column({ space: Space.s }) {
        Row() {
          Row({ space: Space.m }) {
            SymbolGlyph(Icons.search)
              .fontSize(Size.icon)
              .fontColor([AppColors.iconSecondary])
            Text($r('app.string.map_search_hint'))
              .fontSize(Type.body)
              .fontColor(AppColors.textSecondary)
              .layoutWeight(1)
          }
          .id('search_bar')
          .layoutWeight(1)
          .height(Size.button)
          .padding({ left: Space.l })
          .onClick(() => { this.pathStack.pushPathByName('Search', ''); })

          Row() {
            SymbolGlyph(Icons.bookmark).fontSize(Size.icon).fontColor([AppColors.icon])
          }
          .id('saved_button')
          .width(Size.tap)
          .height(Size.tap)
          .justifyContent(FlexAlign.Center)
          .accessibilityText($r('app.string.map_saved_places'))
          .onClick(() => { this.pathStack.pushPathByName('Saved', ''); })

          Row() {
            SymbolGlyph(Icons.settings).fontSize(Size.icon).fontColor([AppColors.icon])
          }
          .id('settings_button')
          .width(Size.tap)
          .height(Size.tap)
          .justifyContent(FlexAlign.Center)
          .accessibilityText($r('app.string.map_settings'))
          .onClick(() => { this.pathStack.pushPathByName('Settings', ''); })
        }
        .width(`calc(100% - ${Space.m * 2}vp)`)
        .height(Size.button)
        .margin({ left: Space.m })
        .padding({ right: Space.s })
        .borderRadius(Radius.pill)
        .backgroundColor($r('app.color.map_overlay_surface'))
        .shadow({ radius: 8, color: AppColors.divider, offsetY: 2 })

        if (this.settings.categoryChips !== 'hidden') {
          Scroll() {
            Row({ space: Space.s }) {
              ForEach(this.search.chipKinds(), (kind: string) => {
                CategoryChip({
                  kind: kind,
                  label: this.search.categoryLabel(kind),
                  onTap: () => {
                    this.search.setCategory(kind);
                    this.pathStack.pushPathByName('Results', '');
                  }
                })
              }, (kind: string) => kind)
            }
            .padding({ top: Space.xs, bottom: Space.s, left: Space.m })
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .align(Alignment.Start)
          .width('100%')
        }

        Row() {
          Blank()
          Column({ space: Space.s }) {
            RoundMapButton({
              symbol: $r('sys.symbol.rectangle_on_square'),
              label: $r('app.string.map_layers'),
              eid: 'layers_button',
              onTap: () => { this.pathStack.pushPathByName('Layers', ''); }
            })
            if (this.bearing !== 0 || this.tilt > 0) {
              RoundMapButton({
                symbol: $r('sys.symbol.compass'),
                label: $r('app.string.map_compass'),
                eid: 'compass',
                onTap: () => { this.velaMap.resetNorth(); }
              })
            }
          }
        }
        .width('100%')
        .padding({ left: Space.m, right: Space.m })
        .hitTestBehavior(HitTestMode.Transparent)
      }
      .width('100%')
      .padding({ top: Space.xxl + Space.m })
      .hitTestBehavior(HitTestMode.Transparent)
      }

      Column() {
       Row() {
        Column({ space: Space.xs }) {
          if (!this.panelOpen) {
            ScaleBarView({ label: this.scaleLabel, barWidth: this.scaleWidth })
          }
          Text($r('app.string.map_credit'))
            .id('map_credit')
            .fontSize(Type.caption)
            .fontColor(AppColors.textSecondary)
            .constraintSize({ minHeight: 16 })
        }
        .alignItems(HorizontalAlign.Start)
        .padding(Space.s)
        .borderRadius(Radius.s)
        .backgroundColor($r('app.color.map_overlay_surface'))
        .margin({ left: Space.m, bottom: Space.l })
        .hitTestBehavior(HitTestMode.None)
        Blank()
        if (!this.panelOpen) {
          RoundMapButton({
            symbol: $r('sys.symbol.scope'),
            label: $r('app.string.map_locate'),
            eid: 'locate_button',
            tint: AppColors.brand,
            onTap: () => { this.locate(); }
          })
            .margin({ right: Space.m, bottom: Space.l })
        }
      }
       .width('100%')
       .alignItems(VerticalAlign.Bottom)
       .hitTestBehavior(HitTestMode.Transparent)
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.End)
      .hitTestBehavior(HitTestMode.Transparent)

      ConfirmDialog({
        shown: this.locationOff,
        title: $r('app.string.map_location_off'),
        showCancel: false,
        onConfirm: () => { this.locationOff = false; },
        onCancel: () => { this.locationOff = false; }
      })
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)
      .id('page_Map')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.background)
  }
}
