// Vela's DemoTrace: a planned route as a timed list of replay fixes (one per simulated second) and the driver that plays them.
// The speed profile is one linear pass over a grid along the line; the fixes are made one at a time, as they are played,
// so Start never builds the whole drive on the UI thread.
import { Fix, LocationSource } from '../location/LocationSource';
import { Route } from '../Route';
import { RouteStep } from '../RouteStep';
import { bearingBetween, LineCursor, RouteLine } from './NavGeo';

const GRID_M = 5;
/** At most this many grid points: beyond 500 km the grid widens instead of growing. */
const MAX_GRID_POINTS = 100000;
export const MIN_CRUISE_MPS = 4.5;
export const MAX_CRUISE_MPS = 38;
const DEFAULT_MPS = 13.4;
const ACCEL = 1.8;
const BRAKE = 2.2;
const TURN_WINDOW_M = 12;
const CRAWL_MPS = 1;
export const START_HOLD_S = 3;

/** The speed a bend of that many degrees is taken at, m/s. */
export function demoTurnSpeed(deg: number): number {
  if (deg < 18) {
    return Number.MAX_VALUE;
  }
  if (deg < 40) {
    return 13;
  }
  if (deg < 70) {
    return 8;
  }
  if (deg < 120) {
    return 5;
  }
  return 3;
}

/** A step's pace: its length over its time within 4.5–38 m/s; -1 when it has no usable length or time. */
export function demoPace(meters: number, seconds: number): number {
  if (meters > 5 && seconds > 1) {
    return Math.max(MIN_CRUISE_MPS, Math.min(MAX_CRUISE_MPS, meters / seconds));
  }
  return -1;
}

/**
 * The route driven the way a car would: each step at its pace, bends slowed, pulling away at 1.8 m/s² and braking at
 * 2.2 m/s², a 3 s hold at the start and a stop at the end. stepDurationsS (one per step, the time of the leg after it)
 * is optional; without it the whole route's pace is used. next() gives the fixes one by one, null after the last.
 */
export class DemoTrace {
  private line: RouteLine;
  private total: number;
  private n: number = 0;
  private ds: number = GRID_M;
  private limit: number[] = [];
  private here: LineCursor;
  private ahead: LineCursor;
  private heading: number = 0;
  private m: number = 0;
  private t: number = 0;
  private held: number = 0;
  private finished: boolean = false;

  constructor(route: Route, steps: RouteStep[], stepDurationsS: number[] = []) {
    this.line = new RouteLine(route.lats, route.lngs);
    this.total = this.line.totalM;
    this.here = new LineCursor(this.line);
    this.ahead = new LineCursor(this.line);
    if (this.line.size() < 2 || this.total <= 0) {
      this.finished = true;
      return;
    }
    this.profile(route, steps, stepDurationsS);
    const first = this.line.pointAt(0);
    const ahead0 = this.line.pointAt(Math.min(this.total, GRID_M));
    this.heading = bearingBetween(first[0], first[1], ahead0[0], ahead0[1]);
  }

  /** The speed limit at each grid point: step paces, bends, then the braking and the acceleration passes. */
  private profile(route: Route, steps: RouteStep[], stepDurationsS: number[]): void {
    const total = this.total;
    const n = Math.max(1, Math.ceil(total / Math.max(GRID_M, total / MAX_GRID_POINTS)));
    const ds = total / n;
    this.n = n;
    this.ds = ds;
    const base = demoPace(route.distanceM, route.durationS);
    const limit: number[] = new Array<number>(n + 1);
    for (let i = 0; i <= n; i++) {
      limit[i] = base > 0 ? base : DEFAULT_MPS;
    }
    if (stepDurationsS.length > 0 && steps.length > 1) {
      const marks = this.line.stepMarks(steps);
      for (let k = 0; k < steps.length - 1 && k < stepDurationsS.length; k++) {
        const v = demoPace(marks[k + 1] - marks[k], stepDurationsS[k]);
        if (v < 0) {
          continue;
        }
        const to = Math.min(n, Math.floor(marks[k + 1] / ds));
        for (let i = Math.ceil(marks[k] / ds); i <= to; i++) {
          limit[i] = v;
        }
      }
    }
    // Three cursors, behind, at and ahead of each grid point: every one only moves forward.
    const back = new LineCursor(this.line);
    const at = new LineCursor(this.line);
    const fwd = new LineCursor(this.line);
    for (let i = 1; i < n; i++) {
      const m = i * ds;
      if (m < TURN_WINDOW_M || m > total - TURN_WINDOW_M) {
        continue;
      }
      const a = back.pointAt(m - TURN_WINDOW_M);
      const p = at.pointAt(m);
      const b = fwd.pointAt(m + TURN_WINDOW_M);
      const turn = Math.abs(((bearingBetween(p[0], p[1], b[0], b[1]) - bearingBetween(a[0], a[1], p[0], p[1]) + 540) % 360) - 180);
      limit[i] = Math.min(limit[i], demoTurnSpeed(turn));
    }
    limit[n] = 0;
    for (let i = n - 1; i >= 0; i--) {
      limit[i] = Math.min(limit[i], Math.sqrt(limit[i + 1] * limit[i + 1] + 2 * BRAKE * ds));
    }
    limit[0] = Math.min(limit[0], CRAWL_MPS);
    for (let i = 1; i <= n; i++) {
      limit[i] = Math.min(limit[i], Math.sqrt(limit[i - 1] * limit[i - 1] + 2 * ACCEL * ds));
    }
    this.limit = limit;
  }

  /** The next fix of the drive (timeMs from the start of the trace), or null when it is over. */
  next(): Fix | null {
    if (this.finished) {
      return null;
    }
    if (this.held < START_HOLD_S) {
      const first = this.line.pointAt(0);
      const f = new Fix(first[0], first[1], 5, 0, this.heading, this.t, 'replay');
      this.held++;
      this.t += 1000;
      return f;
    }
    if (this.m < this.total) {
      const limit = this.limit;
      const f = this.m / this.ds;
      const i = Math.min(this.n - 1, Math.floor(f));
      const v = Math.max(CRAWL_MPS, limit[i] + (limit[i + 1] - limit[i]) * (f - i));
      const p = this.here.pointAt(this.m);
      const ahead = this.ahead.pointAt(Math.min(this.total, this.m + GRID_M));
      if (Math.hypot((ahead[0] - p[0]) * 111320, (ahead[1] - p[1]) * 111320 * Math.cos(p[0] * Math.PI / 180)) > 0.5) {
        this.heading = bearingBetween(p[0], p[1], ahead[0], ahead[1]);
      }
      const fix = new Fix(p[0], p[1], 5, v, this.heading, this.t, 'replay');
      this.m += v;
      this.t += 1000;
      return fix;
    }
    const end = this.line.pointAt(this.total);
    this.finished = true;
    return new Fix(end[0], end[1], 5, 0, this.heading, this.t, 'replay');
  }
}

/** The whole trace at once (for the tests): the fixes DemoTrace.next() gives, in order. */
export function demoFixes(route: Route, steps: RouteStep[], stepDurationsS: number[] = []): Fix[] {
  const trace = new DemoTrace(route, steps, stepDurationsS);
  const out: Fix[] = [];
  let f = trace.next();
  while (f !== null) {
    out.push(f);
    f = trace.next();
  }
  return out;
}

/** Emits the trace through LocationSource.pushReplay, one fix per simulated second, every 1/speed s of real time. */
export class DemoDriver {
  private timer: number = -1;
  private trace: DemoTrace | null = null;
  private startMs: number = 0;

  start(trace: DemoTrace, demoSpeed: number, onDone: () => void): void {
    this.stop();
    this.trace = trace;
    this.startMs = Date.now();
    const period = Math.max(20, Math.round(1000 / Math.max(1, demoSpeed)));
    this.timer = setInterval(() => {
      const tr = this.trace;
      const f = tr !== null ? tr.next() : null;
      if (f === null) {
        this.stop();
        onDone();
        return;
      }
      LocationSource.getInstance().pushReplay(new Fix(f.lat, f.lng, f.accuracyM, f.speedMps, f.bearingDeg, this.startMs + f.timeMs, 'replay'));
    }, period);
  }

  stop(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
    this.trace = null;
  }
}
