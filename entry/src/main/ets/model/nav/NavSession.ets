// A drive over one route: the engine per fix, the reroute, the arrival, the ETA and the alert bands. Port of Vela's NavSession.
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Fix } from '../location/LocationSource';
import { Route } from '../Route';
import { RouteStep } from '../RouteStep';
import { distanceM } from '../Support';
import { advanceM, clamp, EngineUpdate, NavEngine } from './NavEngine';
import { RouteLine } from './NavGeo';
import { NavEvent, NavState } from './NavModels';
import { abbreviateRoad, roadOfInstruction, thenShown } from './NavStrings';

const TAG = 'VelaNav';
const DOMAIN = 0x0000;

export const REROUTE_GAP_MS = 10000;
export const REROUTE_END_TOLERANCE_M = 500;
export const ARRIVE_ALONG_M = 25;
export const ARRIVE_LINE_M = 40;
export const ARRIVE_STOPPED_M = 50;
export const ARRIVE_STOPPED_PERP_M = 60;
export const FALLBACK_MPS = 13.4;
export const ETA_TRUST = 0.7;

export type RouteFetcher = (fix: Fix, mode: string) => Promise<Route | null>;
export type StepsOf = (route: Route) => RouteStep[];

/** near at max(150 m, v·10 s) rounded to 50 m. */
export function nearBandM(speedMps: number): number {
  return Math.round(Math.max(150, Math.max(0, speedMps) * 10) / 50) * 50;
}

/** now at v·2.5 s within 25–90 m. */
export function nowBandM(speedMps: number): number {
  return clamp(Math.max(0, speedMps) * 2.5, 25, 90);
}

/** Seconds left: the current step pro-rated, plus the later steps; the remaining distance over 13.4 m/s when the steps hold under 70% of the route's time. */
export function etaSeconds(marks: number[], stepDurS: number[], routeDurationS: number, stepIndex: number, travelledM: number, remainingM: number): number {
  let all = 0;
  for (let k = 0; k < stepDurS.length; k++) {
    all += stepDurS[k];
  }
  if (all < ETA_TRUST * routeDurationS || marks.length < 2) {
    return remainingM / FALLBACK_MPS;
  }
  const cur = Math.max(0, stepIndex - 1);
  const len = marks[stepIndex] - marks[cur];
  const frac = len > 0 ? clamp((marks[stepIndex] - travelledM) / len, 0, 1) : 0;
  let s = frac * stepDurS[cur];
  for (let k = stepIndex; k < stepDurS.length; k++) {
    s += stepDurS[k];
  }
  return s;
}

/** The time of each step's leg: the route's duration shared by length, unless the caller knows better. */
export function proportionalDurations(marks: number[], routeDurationS: number): number[] {
  const out: number[] = [];
  const total = marks.length > 0 ? marks[marks.length - 1] : 0;
  for (let k = 0; k < marks.length; k++) {
    const len = k + 1 < marks.length ? marks[k + 1] - marks[k] : 0;
    out.push(total > 0 ? routeDurationS * len / total : 0);
  }
  return out;
}

export function sideOf(type: string, modifier: string): string {
  if (type === 'uturn' || modifier.indexOf('left') >= 0) {
    return 'left';
  }
  if (modifier.indexOf('right') >= 0) {
    return 'right';
  }
  return 'straight';
}

export class NavSession {
  readonly state: NavState;
  readonly demo: boolean;
  readonly mode: string;
  onEvent: (e: NavEvent) => void = (e: NavEvent): void => {};
  /** The clock, replaceable so the tests can drive time. */
  now: () => number = (): number => Date.now();
  private route: Route;
  private steps: RouteStep[];
  private engine: NavEngine;
  private stepDurS: number[];
  private durOverride: number[];
  private fetcher: RouteFetcher | null;
  private stepsOf: StepsOf;
  private destLat: number;
  private destLng: number;
  private alerted: Set<string> = new Set<string>();
  private fetching: boolean = false;
  private pending: Promise<void> = Promise.resolve();
  private lastAdoptedMs: number = -REROUTE_GAP_MS;
  private backOnOldLine: number = 0;
  private startMs: number = 0;
  private arrived: boolean = false;
  private wasOff: boolean = false;

  constructor(state: NavState, route: Route, steps: RouteStep[], mode: string, demo: boolean, fetcher: RouteFetcher | null, stepsOf: StepsOf, stepDurationsS: number[] = []) {
    this.state = state;
    this.route = route;
    this.steps = steps.slice();
    this.mode = mode;
    this.demo = demo;
    this.fetcher = demo ? null : fetcher;
    this.stepsOf = stepsOf;
    this.durOverride = stepDurationsS.slice();
    const line = new RouteLine(route.lats, route.lngs);
    const marks = line.stepMarks(this.steps);
    this.engine = new NavEngine(line, marks, mode);
    this.stepDurS = this.durOverride.length === marks.length ? this.durOverride : proportionalDurations(marks, route.durationS);
    this.destLat = route.lats.length > 0 ? route.lats[route.lats.length - 1] : 0;
    this.destLng = route.lngs.length > 0 ? route.lngs[route.lngs.length - 1] : 0;
    this.startMs = this.now();
    this.state.stepCount = this.steps.length;
    this.state.stepIndex = this.engine.stepIndex;
    this.state.mode = mode;
    this.state.demo = demo;
    this.state.phase = 'driving';
    this.showStep(this.engine.stepIndex, 0);
    this.state.remainingM = this.engine.line.totalM;
    this.state.remainingS = etaSeconds(this.engine.marks, this.stepDurS, route.durationS, this.engine.stepIndex, 0, this.engine.line.totalM);
    this.state.etaMs = this.now() + this.state.remainingS * 1000;
    hilog.info(DOMAIN, TAG, 'nav step %{public}d/%{public}d', this.engine.stepIndex + 1, this.steps.length);
  }

  /** The steps from the next maneuver. */
  remainingSteps(): RouteStep[] {
    return this.steps.slice(this.engine.stepIndex);
  }

  /** The distance along the line of each step (for the tests and the controller). */
  marks(): number[] {
    return this.engine.marks.slice();
  }

  /** Resolves when no reroute request is in flight. */
  idle(): Promise<void> {
    return this.pending;
  }

  private showStep(index: number, distToManeuverM: number): void {
    const s = this.state;
    const step = this.steps[index];
    if (step === undefined) {
      return;
    }
    s.stepIndex = index;
    s.maneuverType = step.maneuverType;
    s.maneuverModifier = step.modifier;
    s.instruction = step.instruction;
    s.distanceToManeuverM = distToManeuverM;
    const next = this.steps[index + 1];
    const marks = this.engine.marks;
    if (next !== undefined && thenShown(marks[index + 1] - marks[index])) {
      s.thenShown = true;
      s.thenType = next.maneuverType;
      s.thenModifier = next.modifier;
      s.thenInstruction = next.instruction;
    } else {
      s.thenShown = false;
      s.thenType = '';
      s.thenModifier = '';
      s.thenInstruction = '';
    }
    const prev = this.steps[Math.max(0, index - 1)];
    const road = roadOfInstruction(prev.instruction);
    s.roadName = road !== '' ? abbreviateRoad(road) : s.roadName;
  }

  /** One fix: updates the state, returns what happened. */
  onFix(fix: Fix): NavEvent[] {
    const events: NavEvent[] = [];
    if (this.arrived) {
      return events;
    }
    const u = this.engine.update(fix);
    const s = this.state;
    s.lat = u.lat;
    s.lng = u.lng;
    s.headingDeg = u.headingDeg;
    s.speedMps = u.speedMps;
    s.travelledM = u.travelledM;
    s.remainingM = u.remainingM;
    const secs = etaSeconds(this.engine.marks, this.stepDurS, this.route.durationS, u.stepIndex, u.travelledM, u.remainingM);
    s.remainingS = secs;
    s.etaMs = this.now() + secs * 1000;
    if (u.stepAdvanced) {
      this.showStep(u.stepIndex, u.distToManeuverM);
      const e = new NavEvent('step');
      e.index = u.stepIndex;
      events.push(e);
      hilog.info(DOMAIN, TAG, 'nav step %{public}d/%{public}d', u.stepIndex + 1, this.steps.length);
    } else {
      s.distanceToManeuverM = u.distToManeuverM;
    }
    // Arrival, on the last step.
    if (u.stepIndex >= this.steps.length - 1 && this.arrivedBy(u, fix)) {
      this.arrived = true;
      s.phase = 'arrived';
      s.tripS = Math.max(0, (this.now() - this.startMs) / 1000);
      s.tripM = this.engine.line.totalM;
      s.remainingM = 0;
      s.remainingS = 0;
      s.distanceToManeuverM = 0;
      events.push(new NavEvent('arrived'));
      hilog.info(DOMAIN, TAG, 'nav arrived');
      this.recordEvents(events);
      return events;
    }
    this.alerts(u, events);
    this.offRoute(u, fix, events);
    this.recordEvents(events);
    return events;
  }

  private recordEvents(events: NavEvent[]): void {
    for (let i = 0; i < events.length; i++) {
      this.onEvent(events[i]);
    }
  }

  private arrivedBy(u: EngineUpdate, fix: Fix): boolean {
    if (u.remainingM <= ARRIVE_ALONG_M) {
      return true;
    }
    if (distanceM(fix.lat, fix.lng, this.destLat, this.destLng) <= ARRIVE_LINE_M) {
      return true;
    }
    const stopped = fix.speedMps >= 0 && fix.speedMps < 1;
    return u.remainingM <= ARRIVE_STOPPED_M && stopped && u.perpM <= ARRIVE_STOPPED_PERP_M;
  }

  private alerts(u: EngineUpdate, events: NavEvent[]): void {
    const idx = u.stepIndex;
    if (idx >= this.steps.length - 1) {
      return;
    }
    const step = this.steps[idx];
    const side = sideOf(step.maneuverType, step.modifier);
    const nowKey = `${idx}_now`;
    const nearKey = `${idx}_near`;
    if (u.distToManeuverM <= nowBandM(u.speedMps) && !this.alerted.has(nowKey)) {
      this.alerted.add(nowKey);
      this.alerted.add(nearKey);
      events.push(this.alertEvent('now', side));
    } else if (u.distToManeuverM <= nearBandM(u.speedMps) && !this.alerted.has(nearKey)) {
      this.alerted.add(nearKey);
      events.push(this.alertEvent('near', side));
    }
  }

  private alertEvent(band: string, side: string): NavEvent {
    const e = new NavEvent('alert');
    e.band = band;
    e.side = side;
    return e;
  }

  private offRoute(u: EngineUpdate, fix: Fix, events: NavEvent[]): void {
    const s = this.state;
    if (this.fetching) {
      this.backOnOldLine = u.inCorridor ? this.backOnOldLine + 1 : 0;
    }
    if (u.offRoute && !this.wasOff) {
      events.push(new NavEvent('offroute'));
      hilog.info(DOMAIN, TAG, 'nav offroute');
    }
    this.wasOff = u.offRoute;
    if (!this.demo) {
      s.phase = u.offRoute ? 'rerouting' : 'driving';
    }
    if (u.offRoute && !this.demo && this.fetcher !== null && !this.fetching && this.now() - this.lastAdoptedMs >= REROUTE_GAP_MS) {
      this.fetching = true;
      this.backOnOldLine = 0;
      this.pending = this.runReroute(fix, this.fetcher);
    }
  }

  private async runReroute(fix: Fix, fetcher: RouteFetcher): Promise<void> {
    let next: Route | null = null;
    try {
      next = await fetcher(fix, this.mode);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'reroute failed: %{public}s', (e as Error).message);
    }
    this.fetching = false;
    if (next === null || this.arrived || this.backOnOldLine >= 2) {
      return;
    }
    const n = next.lats.length;
    if (n < 2 || distanceM(next.lats[n - 1], next.lngs[n - 1], this.destLat, this.destLng) > REROUTE_END_TOLERANCE_M) {
      return;
    }
    const steps = this.stepsOf(next);
    if (steps.length < 2) {
      return;
    }
    this.adopt(next, steps);
  }

  private adopt(next: Route, steps: RouteStep[]): void {
    this.route = next;
    this.steps = steps;
    const line = new RouteLine(next.lats, next.lngs);
    const marks = line.stepMarks(steps);
    this.engine = new NavEngine(line, marks, this.mode);
    this.stepDurS = proportionalDurations(marks, next.durationS);
    this.alerted.clear();
    this.wasOff = false;
    this.lastAdoptedMs = this.now();
    const s = this.state;
    s.stepCount = steps.length;
    s.phase = 'driving';
    this.showStep(this.engine.stepIndex, marks[this.engine.stepIndex]);
    s.remainingM = line.totalM;
    s.remainingS = next.durationS;
    s.etaMs = this.now() + next.durationS * 1000;
    const e = new NavEvent('reroute');
    e.index = steps.length;
    hilog.info(DOMAIN, TAG, 'nav reroute steps=%{public}d', steps.length);
    hilog.info(DOMAIN, TAG, 'nav step %{public}d/%{public}d', this.engine.stepIndex + 1, steps.length);
    this.onEvent(e);
  }

  /** The advance distance at a speed (for the tests). */
  static advanceAt(speedMps: number): number {
    return advanceM(speedMps);
  }
}
