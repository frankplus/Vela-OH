// The one drive of the app: starts it (demo or real fixes), feeds the session, gives the alerts and ends it.
import type { common } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { DirectionsStore } from '../DirectionsStore';
import { Fix, LocationSource } from '../location/LocationSource';
import { Place } from '../Place';
import { Route } from '../Route';
import { RouteStep } from '../RouteStep';
import { SettingsStore } from '../SettingsStore';
import { distanceM, sleep } from '../Support';
import { DemoDriver, DemoTrace } from './DemoTrace';
import { NavFeedback } from './NavFeedback';
import { NavEvent, NavState } from './NavModels';
import { NavSession } from './NavSession';

const TAG = 'VelaNav';
const DOMAIN = 0x0000;
/** From further than this from the user is replaced by the user's location. */
export const START_FROM_ME_M = 150;
const FIX_WAIT_MS = 8000;

export class NavController {
  private static instance: NavController | null = null;

  static getInstance(): NavController {
    if (NavController.instance === null) {
      NavController.instance = new NavController();
    }
    return NavController.instance;
  }

  readonly state: NavState = new NavState();
  private session: NavSession | null = null;
  private driver: DemoDriver = new DemoDriver();
  private feedback: NavFeedback = new NavFeedback();
  private ctx: common.UIAbilityContext | null = null;
  private fixListener: ((fix: Fix) => void) | null = null;
  private realFixes: boolean = false;

  /**
   * Starts the drive on the selected route of DirectionsStore: 'started', 'started_from_here' (From was a place far from
   * the user, the route is planned again from the user), 'denied' (no permission or no fix) or 'no_route'.
   */
  async start(ctx: common.UIAbilityContext): Promise<string> {
    const ds = DirectionsStore.getInstance();
    const settings = SettingsStore.getInstance().get();
    const demo = settings.demoDrive;
    const mode = ds.mode();
    let route = ds.selected();
    if (route === null || ds.steps().length < 2) {
      return 'no_route';
    }
    let result = 'started';
    if (!demo) {
      const ls = LocationSource.getInstance();
      if (!ls.hasPermission()) {
        const granted = await ls.requestPermission(ctx);
        if (!granted) {
          return 'denied';
        }
      }
      ls.startNavigation();
      const fix = await this.gpsFix();
      if (fix === null) {
        ls.stop();
        return 'denied';
      }
      const from = ds.from();
      if (from === null || distanceM(from.lat, from.lng, fix.lat, fix.lng) > START_FROM_ME_M) {
        ds.setFrom('my_location');
        try {
          const list = await ds.fetch(mode);
          route = list.length > 0 ? list[0] : null;
        } catch (e) {
          hilog.error(DOMAIN, TAG, 'route from here failed: %{public}s', (e as Error).message);
          route = null;
        }
        if (route === null) {
          ls.stop();
          return 'no_route';
        }
        ds.select(0);
        result = 'started_from_here';
      }
    }
    this.begin(ctx, route, ds.steps(), mode, demo);
    return result;
  }

  private begin(ctx: common.UIAbilityContext, route: Route, steps: RouteStep[], mode: string, demo: boolean): void {
    this.teardown();
    const ds = DirectionsStore.getInstance();
    const settings = SettingsStore.getInstance().get();
    this.state.reset();
    const session = new NavSession(this.state, route, steps, mode, demo,
      (fix: Fix, m: string): Promise<Route | null> => ds.reroute(fix, m),
      (r: Route): RouteStep[] => ds.stepsOf(r));
    session.onEvent = (e: NavEvent): void => {
      this.handle(e);
    };
    this.session = session;
    this.ctx = ctx;
    this.realFixes = !demo;
    const to: Place | null = ds.to();
    this.state.destName = to !== null ? to.name : '';
    this.state.destAddress = to !== null ? to.address : '';
    this.state.active = true;
    hilog.info(DOMAIN, TAG, 'nav start mode=%{public}s demo=%{public}s steps=%{public}d', mode, demo ? 'true' : 'false', steps.length);
    const listener = (fix: Fix): void => {
      const wanted = this.realFixes ? 'gps' : 'replay';
      if (fix.source === wanted && this.session !== null) {
        this.session.onFix(fix);
      }
    };
    this.fixListener = listener;
    LocationSource.getInstance().addListener(listener);
    this.keepScreenOn(ctx, settings.keepScreenOn);
    if (demo) {
      this.driver.start(new DemoTrace(route, steps), settings.demoSpeed, (): void => {
        this.driver.stop();
      });
    }
  }

  private async gpsFix(): Promise<Fix | null> {
    const ls = LocationSource.getInstance();
    const have = ls.lastFix();
    if (have !== null && have.source === 'gps' && !ls.isStale()) {
      return have;
    }
    let waited = 0;
    while (waited < FIX_WAIT_MS) {
      await sleep(250);
      waited += 250;
      const f = ls.lastFix();
      if (f !== null && f.source === 'gps') {
        return f;
      }
    }
    return null;
  }

  private handle(e: NavEvent): void {
    if (e.kind === 'alert') {
      hilog.info(DOMAIN, TAG, 'nav alert band=%{public}s side=%{public}s', e.band, e.side);
      this.feedback.alert(e.band, e.side);
    } else if (e.kind === 'offroute') {
      this.feedback.reroute(Date.now());
    } else if (e.kind === 'arrived') {
      this.driver.stop();
      if (this.realFixes) {
        LocationSource.getInstance().stop();
      }
    }
  }

  private keepScreenOn(ctx: common.UIAbilityContext, on: boolean): void {
    hilog.info(DOMAIN, TAG, 'nav keep screen on=%{public}s', on ? 'true' : 'false');
    if (!on) {
      return;
    }
    window.getLastWindow(ctx).then((w: window.Window) => w.setWindowKeepScreenOn(true)).catch((e: Error) => {
      hilog.error(DOMAIN, TAG, 'keep screen on failed: %{public}s', e.message);
    });
  }

  private teardown(): void {
    this.driver.stop();
    this.feedback.stop();
    const l = this.fixListener;
    if (l !== null) {
      LocationSource.getInstance().removeListener(l);
      this.fixListener = null;
    }
  }

  /** Stops the fixes and the feedback, lets the screen sleep again and marks the drive over. */
  end(): void {
    const was = this.state.active;
    this.teardown();
    if (this.realFixes) {
      LocationSource.getInstance().stop();
    }
    const ctx = this.ctx;
    if (ctx !== null) {
      window.getLastWindow(ctx).then((w: window.Window) => w.setWindowKeepScreenOn(false)).catch((e: Error) => {
        hilog.error(DOMAIN, TAG, 'keep screen off failed: %{public}s', e.message);
      });
    }
    this.session = null;
    this.state.active = false;
    if (was) {
      hilog.info(DOMAIN, TAG, 'nav end');
    }
  }

  /** Flips the mute and keeps it. */
  async toggleMute(): Promise<void> {
    await SettingsStore.getInstance().setNavMuted(!SettingsStore.getInstance().get().navMuted);
  }

  /** The steps from the next maneuver; [] without a drive. */
  remainingSteps(): RouteStep[] {
    const s = this.session;
    return s === null ? [] : s.remainingSteps();
  }
}
