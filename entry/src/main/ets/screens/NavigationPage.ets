// Screen "Navigation": turn-by-turn over the one map. It shows NavController's state (the engine and the session are
// model/nav); this screen draws the banner and the bar, and moves the follow camera.
import { hilog } from '@kit.PerformanceAnalysisKit';
import type { common } from '@kit.AbilityKit';
import { window, uiObserver } from '@kit.ArkUI';
import type { Callback } from '@kit.BasicServicesKit';
import { ConfirmDialog, Icons } from '../kit/Kit';
import { Size, Space, Type } from '../theme/Theme';
import { DirectionsStore } from '../model/DirectionsStore';
import { Place } from '../model/Place';
import { Route } from '../model/Route';
import { SettingsStore } from '../model/SettingsStore';
import { distanceM } from '../model/Support';
import { NavController } from '../model/nav/NavController';
import { NavState } from '../model/nav/NavModels';
import { CameraState, GeoPoint, Insets, MapListener, MapPin, VelaMap } from '../map/VelaMap';
import { NavBanner } from '../components/nav/NavBanner';
import { NavBottomBar } from '../components/nav/NavBottomBar';
import { NavArrival, NavArrow, NavRecenter, NavRoundButton } from '../components/nav/NavParts';
import {
  arrowRotation, carTopPadding, easeBearing, followTilt, followZoom, FULL_TILT, TILT_RAMP_MS, tiltRamp,
} from '../components/nav/NavCamera';

const TAG = 'VelaNav';
const DOMAIN = 0x0000;
/** The follow camera's ease between two fixes, ms. */
const FOLLOW_MS = 900;
const OVERVIEW_REFIT_MS = 4000;
const ARROW_SIZE = 48;

@ComponentV2
export struct NavigationPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local nav: NavState = NavController.getInstance().state;
  @Local detached: boolean = false;
  @Local overview: boolean = false;
  @Local headingUp: boolean = true;
  @Local askEnd: boolean = false;
  @Local arrowX: number = 0;
  @Local arrowY: number = 0;
  @Local arrowAngle: number = 0;
  @Local arrowShown: boolean = false;
  @Local mapH: number = 0;
  @Local bannerH: number = 0;
  @Local barH: number = 0;
  private points: GeoPoint[] = [];
  private cumulative: number[] = [];
  private startMs: number = 0;
  private bearing: number = 0;
  private camBearing: number = 0;
  private chosenZoom: number = -1;
  private pinching: boolean = false;
  private overviewTimer: number = -1;
  private listener: MapListener | null = null;
  @Local stepsOpen: boolean = false;
  private switchCb: Callback<uiObserver.NavDestinationSwitchInfo> | null = null;

  aboutToAppear(): void {
    const cb: Callback<uiObserver.NavDestinationSwitchInfo> = (info: uiObserver.NavDestinationSwitchInfo): void => {
      this.stepsOpen = this.pathStack.getAllPathName().includes('Steps');
    };
    this.switchCb = cb;
    this.getUIContext().getUIObserver().on('navDestinationSwitch', cb);
    this.loadRoute();
    const map: VelaMap = VelaMap.shared();
    const to: Place | null = DirectionsStore.getInstance().to();
    const pins: MapPin[] = [];
    if (to !== null) {
      pins.push({ id: 'nav_stop', lat: to.lat, lng: to.lng, title: '', kind: 'stop', selected: true });
    } else if (this.points.length > 0) {
      const last: GeoPoint = this.points[this.points.length - 1];
      pins.push({ id: 'nav_stop', lat: last.lat, lng: last.lng, title: '', kind: 'stop', selected: true });
    }
    map.setNavRoute(this.points);
    map.setPins(pins);
    map.setUserDotVisible(false);
    map.setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
    this.keepScreenOn();
    this.startMs = Date.now();
    this.bearing = this.headingUp ? this.nav.headingDeg : 0;
    this.camBearing = this.bearing;
    const handler: MapListener = {
      onCameraChanged: (camera: CameraState): void => {
        this.camBearing = camera.bearing;
        this.placeArrow();
      },
      onUserGesture: (kind: string): void => {
        if (kind === 'pan') {
          this.detach();
        } else if (kind === 'pinch') {
          this.pinching = true;
        }
      },
      onCameraIdle: (camera: CameraState): void => {
        if (this.pinching) {
          this.pinching = false;
          this.chosenZoom = camera.zoom;
        }
      }
    };
    this.listener = handler;
    map.addListener(handler);
    this.cutToCar();
  }

  aboutToDisappear(): void {
    this.stopOverviewTimer();
    const sc: Callback<uiObserver.NavDestinationSwitchInfo> | null = this.switchCb;
    if (sc !== null) {
      this.getUIContext().getUIObserver().off('navDestinationSwitch', sc);
      this.switchCb = null;
    }
    const l: MapListener | null = this.listener;
    if (l !== null) {
      VelaMap.shared().removeListener(l);
      this.listener = null;
    }
    this.releaseScreen();
  }

  private releaseScreen(): void {
    if (!SettingsStore.getInstance().get().keepScreenOn) {
      return;
    }
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      window.getLastWindow(ctx).then((w: window.Window) => w.setWindowKeepScreenOn(false)).catch((e: Error) => {
        hilog.error(DOMAIN, TAG, 'keep screen off failed: %{public}s', e.message);
      });
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'keep screen off failed: %{public}s', (e as Error).message);
    }
  }

  private loadRoute(): void {
    const route: Route | null = DirectionsStore.getInstance().selected();
    const pts: GeoPoint[] = [];
    const cum: number[] = [];
    if (route !== null) {
      let run: number = 0;
      for (let i = 0; i < route.lats.length; i++) {
        if (i > 0) {
          run += distanceM(route.lats[i - 1], route.lngs[i - 1], route.lats[i], route.lngs[i]);
        }
        pts.push({ lat: route.lats[i], lng: route.lngs[i] });
        cum.push(run);
      }
    }
    this.points = pts;
    this.cumulative = cum;
  }

  private keepScreenOn(): void {
    const on: boolean = SettingsStore.getInstance().get().keepScreenOn;
    hilog.info(DOMAIN, TAG, 'nav keep screen on=%{public}s', on ? 'true' : 'false');
    if (!on) {
      return;
    }
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      window.getLastWindow(ctx).then((w: window.Window) => w.setWindowKeepScreenOn(true)).catch((e: Error) => {
        hilog.error(DOMAIN, TAG, 'keep screen on failed: %{public}s', e.message);
      });
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'keep screen on failed: %{public}s', (e as Error).message);
    }
  }

  private hasFix(): boolean {
    return this.nav.lat !== 0 || this.nav.lng !== 0;
  }

  // The camera cuts flat to the car, then the tilt eases in over about three seconds.
  private cutToCar(): void {
    if (!this.hasFix()) {
      return;
    }
    const map: VelaMap = VelaMap.shared();
    const zoom: number = followZoom(this.nav.speedMps);
    const center: GeoPoint = { lat: this.nav.lat, lng: this.nav.lng };
    const padding: Insets = { top: carTopPadding(this.mapH), bottom: 0, left: 0, right: 0 };
    map.easeTo({ center: center, zoom: zoom, bearing: this.bearing, pitch: 0, padding: padding }, 0);
    map.easeTo({
      center: center, zoom: zoom, bearing: this.bearing, pitch: followTilt(this.headingUp, zoom), padding: padding
    }, TILT_RAMP_MS);
    this.placeArrow();
  }

  @Monitor('nav.lat', 'nav.lng', 'nav.headingDeg', 'nav.travelledM')
  onFix(): void {
    if (!this.hasFix()) {
      return;
    }
    VelaMap.shared().setNavProgress(this.nav.travelledM);
    this.follow();
    this.placeArrow();
  }

  private follow(): void {
    if (this.detached || this.pinching) {
      return;
    }
    const zoom: number = this.chosenZoom > 0 ? this.chosenZoom : followZoom(this.nav.speedMps);
    const tilt: number = followTilt(this.headingUp, zoom) * tiltRamp(Date.now() - this.startMs);
    this.bearing = this.headingUp ? easeBearing(this.bearing, this.nav.headingDeg, 0.6) : 0;
    VelaMap.shared().easeTo({
      center: { lat: this.nav.lat, lng: this.nav.lng },
      zoom: zoom,
      bearing: this.bearing,
      pitch: Math.min(FULL_TILT, tilt),
      padding: { top: carTopPadding(this.mapH), bottom: 0, left: 0, right: 0 }
    }, FOLLOW_MS);
  }

  private placeArrow(): void {
    if (!this.hasFix()) {
      this.arrowShown = false;
      return;
    }
    const p = VelaMap.shared().screenPoint({ lat: this.nav.lat, lng: this.nav.lng });
    if (p === null) {
      return;
    }
    this.arrowX = p.x;
    this.arrowY = p.y;
    this.arrowAngle = arrowRotation(this.nav.headingDeg, this.camBearing);
    if (!this.arrowShown) {
      hilog.info(DOMAIN, TAG, 'arrow shown x=%{public}d y=%{public}d', Math.round(p.x), Math.round(p.y));
    }
    this.arrowShown = true;
  }

  private detach(): void {
    this.stopOverviewTimer();
    this.overview = false;
    this.detached = true;
  }

  private recenter(): void {
    this.stopOverviewTimer();
    this.overview = false;
    this.detached = false;
    this.chosenZoom = -1;
    VelaMap.shared().setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
    this.follow();
  }

  private stopOverviewTimer(): void {
    if (this.overviewTimer >= 0) {
      clearInterval(this.overviewTimer);
      this.overviewTimer = -1;
    }
  }

  private restOfRoute(): GeoPoint[] {
    const out: GeoPoint[] = [];
    if (this.hasFix()) {
      out.push({ lat: this.nav.lat, lng: this.nav.lng });
    }
    for (let i = 0; i < this.points.length; i++) {
      if (this.cumulative[i] > this.nav.travelledM) {
        out.push(this.points[i]);
      }
    }
    return out;
  }

  private fitRest(): void {
    const rest: GeoPoint[] = this.restOfRoute();
    if (rest.length === 0) {
      return;
    }
    const map: VelaMap = VelaMap.shared();
    map.setInsets({ top: this.bannerH, bottom: this.barH, left: 0, right: 0 });
    map.fitPoints(rest, 17);
  }

  private toggleOverview(): void {
    if (this.overview) {
      this.recenter();
      return;
    }
    this.detached = true;
    this.overview = true;
    this.fitRest();
    this.stopOverviewTimer();
    this.overviewTimer = setInterval(() => { this.fitRest(); }, OVERVIEW_REFIT_MS);
  }

  private toggleHeading(): void {
    this.headingUp = !this.headingUp;
    if (!this.detached) {
      this.follow();
    }
  }

  private requestEnd(): void {
    if (SettingsStore.getInstance().get().confirmEndNav && this.nav.phase !== 'arrived') {
      this.askEnd = true;
      return;
    }
    this.endNavigation();
  }

  // Ends the drive and leaves the bare map: no route, no pins, no panel.
  private endNavigation(): void {
    this.askEnd = false;
    this.stopOverviewTimer();
    const map: VelaMap = VelaMap.shared();
    const l: MapListener | null = this.listener;
    if (l !== null) {
      map.removeListener(l);
      this.listener = null;
    }
    NavController.getInstance().end();
    map.setNavRoute(null);
    map.setRoutes([]);
    map.setPins([]);
    map.setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
    map.setUserDotVisible(true);
    const cam: CameraState = map.camera;
    map.easeTo({
      center: { lat: cam.lat, lng: cam.lng },
      zoom: cam.zoom,
      bearing: this.camBearing,
      pitch: 0,
      padding: { top: 0, bottom: 0, left: 0, right: 0 }
    }, 600);
    DirectionsStore.getInstance().clear();
    this.releaseScreen();
    this.pathStack.clear();
  }

  private openSteps(): void {
    this.pathStack.pushPathByName('Steps', '');
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.TopStart }) {
        Column() {
          if (this.nav.phase === 'arrived') {
            NavArrival({ state: this.nav, onDone: () => { this.endNavigation(); } })
              .padding({ left: Space.s, right: Space.s, top: Space.xl })
          } else {
            NavBanner({ state: this.nav, onHeight: (h: number) => { this.bannerH = h; } })
              .padding({ left: Space.s, right: Space.s, top: Space.xl })
          }
          if (!this.stepsOpen) {
            Row() {
              Blank().hitTestBehavior(HitTestMode.Transparent)
              this.controls()
            }
            .width('100%')
            .padding({ top: Space.l, right: Space.l })
            .hitTestBehavior(HitTestMode.Transparent)
          }
          Column().layoutWeight(1).width('100%').hitTestBehavior(HitTestMode.Transparent)
          if (!this.stepsOpen) {
            this.bottomLeft()
          }
          NavBottomBar({
            state: this.nav,
            onEnd: () => { this.requestEnd(); },
            onSteps: () => { this.openSteps(); },
            onHeight: (h: number) => { this.barH = h; }
          })
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.Transparent)

        if (this.arrowShown) {
          NavArrow()
            .position({ x: this.arrowX - ARROW_SIZE / 2, y: this.arrowY - ARROW_SIZE / 2 })
            .rotate({ angle: this.arrowAngle, centerX: '50%', centerY: '50%' })
            .zIndex(5)
            .hitTestBehavior(HitTestMode.None)
        }

        ConfirmDialog({
          shown: this.askEnd,
          title: $r('app.string.navigation_end_title'),
          message: $r('app.string.navigation_end_message'),
          confirmLabel: $r('app.string.navigation_end_confirm'),
          cancelLabel: $r('app.string.navigation_keep_going'),
          destructive: true,
          onConfirm: () => { this.endNavigation(); },
          onCancel: () => { this.askEnd = false; }
        })
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)
      .onAreaChange((o: Area, n: Area) => {
        this.mapH = Number(n.height);
      })
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
    .hitTestBehavior(HitTestMode.Transparent)
    .backgroundColor(Color.Transparent)
    .id('page_Navigation')
    .onBackPressed(() => {
      this.askEnd = true;
      return true;
    })
  }

  @Builder
  controls() {
    Column({ space: Space.s }) {
      NavRoundButton({
        symbol: $r('sys.symbol.compass'),
        eid: 'nav_compass',
        label: this.headingUp ? $r('app.string.navigation_heading_up') : $r('app.string.navigation_north_up'),
        onTap: () => { this.toggleHeading(); }
      })
      NavRoundButton({
        symbol: Icons.map,
        eid: 'nav_overview',
        label: $r('app.string.navigation_overview'),
        onTap: () => { this.toggleOverview(); }
      })
      NavRoundButton({
        symbol: SettingsStore.getInstance().get().navMuted ? Icons.mute : Icons.volume,
        eid: 'nav_mute',
        glyphId: SettingsStore.getInstance().get().navMuted ? 'nav_muted' : 'nav_unmuted',
        label: SettingsStore.getInstance().get().navMuted ? $r('app.string.navigation_unmute') :
          $r('app.string.navigation_mute'),
        onTap: () => {
          NavController.getInstance().toggleMute().catch((e: Error) => {
            hilog.error(DOMAIN, TAG, 'mute not saved: %{public}s', e.message);
            this.getUIContext().getPromptAction().showToast({ message: $r('app.string.navigation_mute_failed') });
          });
        }
      })
    }
  }

  @Builder
  bottomLeft() {
    Row({ space: Space.s }) {
      if (this.detached) {
        NavRecenter({ onTap: () => { this.recenter(); } })
      } else if (SettingsStore.getInstance().get().showSpeed) {
        Text(SettingsStore.getInstance().formatSpeed(this.nav.speedMps))
          .id('nav_speed')
          .constraintSize({ minHeight: Size.tap })
          .padding({ left: Space.m, right: Space.m })
          .textAlign(TextAlign.Center)
          .fontSize(Type.body)
          .fontWeight(FontWeight.Medium)
          .fontColor($r('app.color.navigation_pill_ink'))
          .backgroundColor($r('app.color.navigation_pill'))
          .borderRadius(Size.tap / 2)
      }
      if (this.nav.roadName.length > 0) {
        Text(this.nav.roadName)
          .id('nav_road')
          .constraintSize({ minHeight: Size.tap })
          .padding({ left: Space.m, right: Space.m })
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .fontSize(Type.secondary)
          .fontColor($r('app.color.navigation_pill_ink'))
          .backgroundColor($r('app.color.navigation_pill'))
          .borderRadius(Size.tap / 2)
      }
    }
    .width('100%')
    .padding({ left: Space.l, right: Space.l, bottom: Space.s })
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
