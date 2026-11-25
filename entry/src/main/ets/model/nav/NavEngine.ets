// The per-fix engine, pure: snapping to the route, the distance to the next maneuver, step advance and off-route counting.
// Port of Vela's NavEngine.update.
import { Fix } from '../location/LocationSource';
import { distanceM } from '../Support';
import { angleDiff, RouteLine } from './NavGeo';

const SNAP_BEHIND_M = 60;
const SNAP_AHEAD_M = 600;
const SNAP_ACCEPT_M = 60;
const SKIP_BEHIND_M = 75;
const DEST_ZONE_M = 150;
const COUNTS_FOR_REROUTE = 3;

export function clamp(v: number, lo: number, hi: number): number {
  return Math.max(lo, Math.min(hi, v));
}

/** The corridor, in metres, around the route for a mode and an accuracy (3–40 m; 12 m when unknown). */
export function corridorM(mode: string, accuracyM: number): number {
  const acc = accuracyM > 0 ? clamp(accuracyM, 3, 40) : 12;
  if (mode === 'walk') {
    return clamp(8 + 1.8 * acc, 15, 50);
  }
  if (mode === 'bike') {
    return clamp(12 + 1.9 * acc, 18, 55);
  }
  return clamp(18 + 2.0 * acc, 24, 70);
}

/** Twice the corridor, capped at 110, 75 or 60 m. */
export function farM(mode: string, accuracyM: number): number {
  const cap = mode === 'walk' ? 60 : (mode === 'bike' ? 75 : 110);
  return Math.min(2 * corridorM(mode, accuracyM), cap);
}

/** The speed from which a fix counts as moving. */
export function movingFloorMps(mode: string): number {
  return mode === 'walk' ? 0.6 : (mode === 'bike' ? 1.0 : 2.0);
}

/** The distance to a maneuver at which its step advances: v·2.5 s within 5–90 m. */
export function advanceM(speedMps: number): number {
  return clamp(Math.max(0, speedMps) * 2.5, 5, 90);
}

export class EngineUpdate {
  lat: number = 0;
  lng: number = 0;
  accepted: boolean = false;
  perpM: number = 0;
  travelledM: number = 0;
  stepIndex: number = 0;
  stepAdvanced: boolean = false;
  distToManeuverM: number = 0;
  remainingM: number = 0;
  headingDeg: number = 0;
  speedMps: number = 0;
  offRoute: boolean = false;
  rerouteNeeded: boolean = false;
  inCorridor: boolean = true;
  destLineM: number = 0;
}

export class NavEngine {
  readonly line: RouteLine;
  readonly marks: number[];
  readonly mode: string;
  travelledM: number = 0;
  stepIndex: number = 1;
  offCount: number = 0;
  offRoute: boolean = false;
  private destLat: number;
  private destLng: number;

  constructor(line: RouteLine, marks: number[], mode: string) {
    this.line = line;
    this.marks = marks;
    this.mode = mode;
    this.stepIndex = Math.min(1, Math.max(0, marks.length - 1));
    this.destLat = line.lats.length > 0 ? line.lats[line.lats.length - 1] : 0;
    this.destLng = line.lngs.length > 0 ? line.lngs[line.lngs.length - 1] : 0;
  }

  update(fix: Fix): EngineUpdate {
    const out = new EngineUpdate();
    const v = fix.speedMps >= 0 ? fix.speedMps : 0;
    const total = this.line.totalM;
    const snap = this.line.snap(fix.lat, fix.lng, Math.max(0, this.travelledM - SNAP_BEHIND_M), Math.min(total, this.travelledM + SNAP_AHEAD_M), this.travelledM);
    out.accepted = snap.perpM <= SNAP_ACCEPT_M;
    if (out.accepted) {
      this.travelledM = Math.max(this.travelledM, snap.alongM);
    }
    out.perpM = snap.perpM;
    out.travelledM = this.travelledM;
    out.remainingM = Math.max(0, total - this.travelledM);
    out.speedMps = v;
    const here = this.line.pointAt(this.travelledM);
    out.lat = out.accepted ? here[0] : fix.lat;
    out.lng = out.accepted ? here[1] : fix.lng;
    const routeBearing = this.line.bearingAt(this.travelledM);
    out.headingDeg = fix.bearingDeg >= 0 && v >= 1 ? fix.bearingDeg : routeBearing;

    // Step advance: skip what is far behind, then take a maneuver once it is within the advance distance.
    const last = this.marks.length - 1;
    const before = this.stepIndex;
    while (this.stepIndex < last && this.marks[this.stepIndex] < this.travelledM - SKIP_BEHIND_M) {
      this.stepIndex++;
    }
    while (this.stepIndex < last && this.marks[this.stepIndex] - this.travelledM <= advanceM(v)) {
      this.stepIndex++;
    }
    out.stepIndex = this.stepIndex;
    out.stepAdvanced = this.stepIndex !== before;
    out.distToManeuverM = this.marks.length > 0 ? Math.max(0, this.marks[this.stepIndex] - this.travelledM) : 0;

    // Off-route counting.
    const corridor = corridorM(this.mode, fix.accuracyM);
    const far = farM(this.mode, fix.accuracyM);
    const moving = v >= movingFloorMps(this.mode);
    const acc = fix.accuracyM > 0 ? fix.accuracyM : 12;
    const courseOff = fix.bearingDeg >= 0 && v >= 5 && acc <= 30 && angleDiff(fix.bearingDeg, routeBearing) > 60;
    const inCorridor = snap.perpM <= corridor;
    out.inCorridor = inCorridor;
    let add = 0;
    if (snap.perpM > far) {
      add = 2;
    } else if (snap.perpM > corridor && moving) {
      add = 1;
    }
    if (courseOff && add < 1) {
      add = 1;
    }
    if (add > 0) {
      this.offCount += add;
    } else if (inCorridor) {
      this.offCount = 0;
    }
    out.destLineM = distanceM(fix.lat, fix.lng, this.destLat, this.destLng);
    const inDestZone = out.remainingM < DEST_ZONE_M && out.destLineM < DEST_ZONE_M;
    if (inDestZone) {
      this.offCount = Math.min(this.offCount, COUNTS_FOR_REROUTE - 1);
    }
    this.offRoute = this.offCount >= COUNTS_FOR_REROUTE;
    out.offRoute = this.offRoute;
    out.rerouteNeeded = this.offRoute;
    return out;
  }
}
