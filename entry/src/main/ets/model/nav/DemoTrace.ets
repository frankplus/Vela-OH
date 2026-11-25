// Vela's DemoTrace: a planned route as a timed list of replay fixes (one per simulated second) and the driver that plays them.
import { Fix, LocationSource } from '../location/LocationSource';
import { Route } from '../Route';
import { RouteStep } from '../RouteStep';
import { bearingBetween, RouteLine } from './NavGeo';

const GRID_M = 5;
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
 * is optional; without it the whole route's pace is used.
 */
export function demoFixes(route: Route, steps: RouteStep[], stepDurationsS: number[] = []): Fix[] {
  const line = new RouteLine(route.lats, route.lngs);
  const total = line.totalM;
  const out: Fix[] = [];
  if (line.size() < 2 || total <= 0) {
    return out;
  }
  const n = Math.ceil(total / GRID_M);
  const ds = total / n;
  const base = demoPace(route.distanceM, route.durationS);
  const limit: number[] = [];
  for (let i = 0; i <= n; i++) {
    limit.push(base > 0 ? base : DEFAULT_MPS);
  }
  if (stepDurationsS.length > 0 && steps.length > 1) {
    const marks = line.stepMarks(steps);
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
  for (let i = 1; i < n; i++) {
    const m = i * ds;
    if (m < TURN_WINDOW_M || m > total - TURN_WINDOW_M) {
      continue;
    }
    const p = line.pointAt(m);
    const a = line.pointAt(m - TURN_WINDOW_M);
    const b = line.pointAt(m + TURN_WINDOW_M);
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
  const first = line.pointAt(0);
  const ahead0 = line.pointAt(Math.min(total, GRID_M));
  let heading = bearingBetween(first[0], first[1], ahead0[0], ahead0[1]);
  let m = 0;
  let t = 0;
  for (let h = 0; h < START_HOLD_S; h++) {
    out.push(new Fix(first[0], first[1], 5, 0, heading, t, 'replay'));
    t += 1000;
  }
  while (m < total) {
    const f = m / ds;
    const i = Math.min(n - 1, Math.floor(f));
    const v = Math.max(CRAWL_MPS, limit[i] + (limit[i + 1] - limit[i]) * (f - i));
    const p = line.pointAt(m);
    const ahead = line.pointAt(Math.min(total, m + GRID_M));
    if (Math.hypot((ahead[0] - p[0]) * 111320, (ahead[1] - p[1]) * 111320 * Math.cos(p[0] * Math.PI / 180)) > 0.5) {
      heading = bearingBetween(p[0], p[1], ahead[0], ahead[1]);
    }
    out.push(new Fix(p[0], p[1], 5, v, heading, t, 'replay'));
    m += v;
    t += 1000;
  }
  const end = line.pointAt(total);
  out.push(new Fix(end[0], end[1], 5, 0, heading, t, 'replay'));
  return out;
}

/** Emits the trace through LocationSource.pushReplay, one fix per simulated second, every 1/speed s of real time. */
export class DemoDriver {
  private timer: number = -1;
  private index: number = 0;
  private fixes: Fix[] = [];
  private startMs: number = 0;

  start(fixes: Fix[], demoSpeed: number, onDone: () => void): void {
    this.stop();
    this.fixes = fixes;
    this.index = 0;
    this.startMs = Date.now();
    const period = Math.max(20, Math.round(1000 / Math.max(1, demoSpeed)));
    this.timer = setInterval(() => {
      if (this.index >= this.fixes.length) {
        this.stop();
        onDone();
        return;
      }
      const f = this.fixes[this.index];
      this.index++;
      LocationSource.getInstance().pushReplay(new Fix(f.lat, f.lng, f.accuracyM, f.speedMps, f.bearingDeg, this.startMs + f.timeMs, 'replay'));
    }, period);
  }

  stop(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }
}
