// A route as a metric polyline: distances along it, the nearest point inside a window, the bearing, and where each step lies.
import { RouteStep } from '../RouteStep';

const M_PER_DEG = 111320;

export class Snap {
  alongM: number = 0;
  perpM: number = 0;
}

export function angleDiff(a: number, b: number): number {
  return Math.abs(((a - b + 540) % 360 + 360) % 360 - 180);
}

export function bearingBetween(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const p1 = lat1 * Math.PI / 180;
  const p2 = lat2 * Math.PI / 180;
  const dl = (lng2 - lng1) * Math.PI / 180;
  const y = Math.sin(dl) * Math.cos(p2);
  const x = Math.cos(p1) * Math.sin(p2) - Math.sin(p1) * Math.cos(p2) * Math.cos(dl);
  return ((Math.atan2(y, x) * 180 / Math.PI) + 360) % 360;
}

export class RouteLine {
  lats: number[];
  lngs: number[];
  xs: number[] = [];
  ys: number[] = [];
  cum: number[] = [];
  totalM: number = 0;
  private lat0: number;
  private lng0: number;
  private kx: number;

  constructor(lats: number[], lngs: number[]) {
    this.lats = lats.slice();
    this.lngs = lngs.slice();
    this.lat0 = lats.length > 0 ? lats[0] : 0;
    this.lng0 = lngs.length > 0 ? lngs[0] : 0;
    this.kx = Math.cos(this.lat0 * Math.PI / 180) * M_PER_DEG;
    for (let i = 0; i < lats.length; i++) {
      const p = this.toXY(lats[i], lngs[i]);
      this.xs.push(p[0]);
      this.ys.push(p[1]);
      if (i === 0) {
        this.cum.push(0);
      } else {
        const d = Math.hypot(this.xs[i] - this.xs[i - 1], this.ys[i] - this.ys[i - 1]);
        this.cum.push(this.cum[i - 1] + d);
      }
    }
    this.totalM = this.cum.length > 0 ? this.cum[this.cum.length - 1] : 0;
  }

  toXY(lat: number, lng: number): number[] {
    return [(lng - this.lng0) * this.kx, (lat - this.lat0) * M_PER_DEG];
  }

  size(): number {
    return this.lats.length;
  }

  /** The nearest point on segments overlapping [fromM, toM], scored by the perpendicular distance plus 0.02 per metre between it and refM. */
  snap(lat: number, lng: number, fromM: number, toM: number, refM: number): Snap {
    const p = this.toXY(lat, lng);
    const out = new Snap();
    let best = Number.MAX_VALUE;
    // Only the segments inside the window: the first one found by binary search, then forward until the window's end,
    // or until a segment lies so far past refM that its along term alone cannot beat the best score.
    for (let i = this.segmentAt(Math.max(0, fromM)); i + 1 < this.xs.length; i++) {
      if (this.cum[i] > toM) {
        break;
      }
      if (this.cum[i] > refM && 0.02 * (this.cum[i] - refM) > best) {
        break;
      }
      if (this.cum[i + 1] < fromM) {
        continue;
      }
      const dx = this.xs[i + 1] - this.xs[i];
      const dy = this.ys[i + 1] - this.ys[i];
      const len2 = dx * dx + dy * dy;
      let t = len2 > 0 ? ((p[0] - this.xs[i]) * dx + (p[1] - this.ys[i]) * dy) / len2 : 0;
      t = Math.max(0, Math.min(1, t));
      let along = this.cum[i] + t * Math.sqrt(len2);
      along = Math.max(fromM, Math.min(toM, along));
      const px = this.xs[i] + t * dx;
      const py = this.ys[i] + t * dy;
      const perp = Math.hypot(p[0] - px, p[1] - py);
      const score = perp + 0.02 * Math.abs(along - refM);
      if (score < best) {
        best = score;
        out.alongM = along;
        out.perpM = perp;
      }
    }
    if (best === Number.MAX_VALUE) {
      out.alongM = Math.max(fromM, Math.min(toM, refM));
      out.perpM = Number.MAX_VALUE;
    }
    return out;
  }

  /** The first segment whose end lies at or beyond m. */
  segmentAt(m: number): number {
    // Binary search: the first segment i whose end cum[i + 1] is at or beyond m.
    let lo = 0;
    let hi = Math.max(0, this.cum.length - 2);
    while (lo < hi) {
      const mid = (lo + hi) >> 1;
      if (m <= this.cum[mid + 1]) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }

  /** [lat, lng] at a distance along the line. */
  pointAt(m: number): number[] {
    if (this.lats.length === 0) {
      return [0, 0];
    }
    if (this.lats.length === 1 || m <= 0) {
      return [this.lats[0], this.lngs[0]];
    }
    if (m >= this.totalM) {
      return [this.lats[this.lats.length - 1], this.lngs[this.lngs.length - 1]];
    }
    return this.interpolate(this.segmentAt(m), m);
  }

  /** [lat, lng] at a distance along segment i. */
  interpolate(i: number, m: number): number[] {
    const seg = this.cum[i + 1] - this.cum[i];
    const f = seg > 0 ? Math.max(0, Math.min(1, (m - this.cum[i]) / seg)) : 0;
    return [this.lats[i] + (this.lats[i + 1] - this.lats[i]) * f, this.lngs[i] + (this.lngs[i + 1] - this.lngs[i]) * f];
  }

  /** The line's bearing at a distance along it, degrees 0–360. */
  bearingAt(m: number): number {
    if (this.lats.length < 2) {
      return 0;
    }
    const i = this.segmentAt(Math.max(0, Math.min(this.totalM, m)));
    return bearingBetween(this.lats[i], this.lngs[i], this.lats[i + 1], this.lngs[i + 1]);
  }

  /** The distance along the line of each step, never decreasing: the first at 0, the last at the end. */
  stepMarks(steps: RouteStep[]): number[] {
    const marks: number[] = [];
    let prev = 0;
    for (let k = 0; k < steps.length; k++) {
      if (k === 0) {
        marks.push(0);
        continue;
      }
      if (k === steps.length - 1) {
        marks.push(Math.max(prev, this.totalM));
        continue;
      }
      const s = this.snap(steps[k].lat, steps[k].lng, prev, this.totalM, prev);
      prev = Math.max(prev, s.alongM);
      marks.push(prev);
    }
    return marks;
  }
}

/**
 * Points along a line for distances that mostly only increase: the segment cursor moves forward, so a walk over the
 * whole line costs one pass over its segments; a step back falls back to the binary search.
 */
export class LineCursor {
  private line: RouteLine;
  private seg: number = 0;

  constructor(line: RouteLine) {
    this.line = line;
  }

  pointAt(m: number): number[] {
    const l = this.line;
    const n = l.lats.length;
    if (n === 0) {
      return [0, 0];
    }
    if (n === 1 || m <= 0) {
      return [l.lats[0], l.lngs[0]];
    }
    if (m >= l.totalM) {
      return [l.lats[n - 1], l.lngs[n - 1]];
    }
    if (m < l.cum[this.seg]) {
      this.seg = l.segmentAt(m);
    }
    while (this.seg + 2 < l.cum.length && m > l.cum[this.seg + 1]) {
      this.seg++;
    }
    return l.interpolate(this.seg, m);
  }
}
