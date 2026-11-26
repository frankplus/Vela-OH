import { beforeAll, describe, expect, it } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import type { common } from '@kit.AbilityKit';
import { Fix } from '../../../../main/ets/model/location/LocationSource';
import { Route } from '../../../../main/ets/model/Route';
import { RouteStep } from '../../../../main/ets/model/RouteStep';
import { Res } from '../../../../main/ets/model/Support';
import { advanceM, corridorM, farM, NavEngine } from '../../../../main/ets/model/nav/NavEngine';
import { LineCursor, RouteLine } from '../../../../main/ets/model/nav/NavGeo';
import { NavEvent, NavState } from '../../../../main/ets/model/nav/NavModels';
import { etaSeconds, nearBandM, nowBandM, NavSession } from '../../../../main/ets/model/nav/NavSession';
import { abbreviateRoad, phrase, thenShown } from '../../../../main/ets/model/nav/NavStrings';
import { DemoTrace, demoFixes, demoPace, demoTurnSpeed } from '../../../../main/ets/model/nav/DemoTrace';
import { sineTones, vibrationPattern } from '../../../../main/ets/model/nav/NavFeedback';

const LAT = 38.5449;
const LNG0 = -121.7405;
const M_LNG = 111320 * Math.cos(LAT * Math.PI / 180);
const M_LAT = 111320;

function eastOf(m: number, southM: number = 0): number[] {
  return [LAT - southM / M_LAT, LNG0 + m / M_LNG];
}

function stepAt(i: number, type: string, modifier: string, text: string, p: number[]): RouteStep {
  const s = new RouteStep();
  s.index = i;
  s.maneuverType = type;
  s.modifier = modifier;
  s.instruction = text;
  s.lat = p[0];
  s.lng = p[1];
  return s;
}

function routeOf(points: number[][], durationS: number): Route {
  const r = new Route();
  const line = new RouteLine(points.map((p: number[]) => p[0]), points.map((p: number[]) => p[1]));
  r.lats = points.map((p: number[]) => p[0]);
  r.lngs = points.map((p: number[]) => p[1]);
  r.distanceM = line.totalM;
  r.durationS = durationS;
  return r;
}

function fixAt(p: number[], speed: number, bearing: number, acc: number = 5): Fix {
  return new Fix(p[0], p[1], acc, speed, bearing, 0, 'gps');
}

/** 2 km due east, depart and arrive only. */
function straight(): Route {
  const pts: number[][] = [];
  for (let i = 0; i <= 20; i++) {
    pts.push(eastOf(i * 100));
  }
  return routeOf(pts, 120);
}

function straightSteps(): RouteStep[] {
  return [stepAt(0, 'depart', '', 'Head out on 1st Street', eastOf(0)), stepAt(1, 'arrive', '', 'Arrive at your destination', eastOf(2000))];
}

/** East 300 m, then north 300 m: a left turn at 300 m. */
function turning(): Route {
  const pts: number[][] = [];
  for (let i = 0; i <= 30; i++) {
    pts.push(eastOf(i * 10));
  }
  for (let i = 1; i <= 30; i++) {
    pts.push([LAT + i * 10 / M_LAT, LNG0 + 300 / M_LNG]);
  }
  return routeOf(pts, 60);
}

function turningSteps(): RouteStep[] {
  return [
    stepAt(0, 'depart', '', 'Head out on 1st Street', eastOf(0)),
    stepAt(1, 'turn', 'left', 'Turn left onto Oak Avenue', eastOf(300)),
    stepAt(2, 'arrive', '', 'Arrive at your destination', [LAT + 300 / M_LAT, LNG0 + 300 / M_LNG]),
  ];
}

export default function navEngineTest() {
  describe('NavEngine', () => {
    beforeAll(() => {
      const context: common.Context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext().getApplicationContext();
      Res.init(context);
    });

    it('progress_is_monotonic_and_the_distance_runs_along_the_route', 0, () => {
      const route = turning();
      const line = new RouteLine(route.lats, route.lngs);
      const engine = new NavEngine(line, line.stepMarks(turningSteps()), 'drive');
      let last = -1;
      let mono = true;
      for (let m = 0; m <= 280; m += 20) {
        const u = engine.update(fixAt(eastOf(m), 10, 90));
        if (u.travelledM < last) {
          mono = false;
        }
        last = u.travelledM;
      }
      // a fix that falls back 40 m does not move the distance back
      const back = engine.update(fixAt(eastOf(240), 10, 90));
      expect(mono).assertTrue();
      expect(back.travelledM >= last).assertTrue();
      const at100 = new NavEngine(line, line.stepMarks(turningSteps()), 'drive').update(fixAt(eastOf(100), 10, 90));
      expect(Math.abs(at100.distToManeuverM - 200) < 2).assertTrue();
    });

    it('the_step_advances_at_the_clamp', 0, () => {
      expect(advanceM(0)).assertEqual(5);
      expect(advanceM(11)).assertEqual(27.5);
      expect(advanceM(100)).assertEqual(90);
      const route = turning();
      const line = new RouteLine(route.lats, route.lngs);
      const marks = line.stepMarks(turningSteps());
      const far = new NavEngine(line, marks, 'drive').update(fixAt(eastOf(270), 11, 90));
      expect(far.stepIndex).assertEqual(1);
      const near = new NavEngine(line, marks, 'drive').update(fixAt(eastOf(275.5), 11, 90));
      expect(near.stepIndex).assertEqual(2);
    });

    it('the_corridor_depends_on_the_mode', 0, () => {
      expect(corridorM('drive', 12)).assertEqual(42);
      expect(corridorM('drive', 0)).assertEqual(42);
      expect(farM('drive', 40)).assertEqual(110);
      expect(corridorM('walk', 3)).assertEqual(15);
      expect(farM('walk', 40)).assertEqual(60);
      expect(corridorM('bike', 40)).assertEqual(55);
      expect(farM('bike', 40)).assertEqual(75);
    });

    it('a_wrong_turn_reroutes_after_three_counts_with_a_fake_fetcher', 0, async () => {
      const route = straight();
      const steps = straightSteps();
      let calls = 0;
      const newRoute = routeOf([eastOf(24, 80), eastOf(1000, 80), eastOf(1000), eastOf(2000)], 100);
      const newSteps = [stepAt(0, 'depart', '', 'Head out on Side Road', eastOf(24, 80)), stepAt(1, 'turn', 'left', 'Turn left onto Main', eastOf(1000, 80)), stepAt(2, 'arrive', '', 'Arrive at your destination', eastOf(2000))];
      const state = new NavState();
      const session = new NavSession(state, route, steps, 'drive', false,
        async (fix: Fix, mode: string): Promise<Route | null> => {
          calls++;
          return newRoute;
        },
        (r: Route): RouteStep[] => newSteps);
      const events: NavEvent[] = [];
      session.onEvent = (e: NavEvent): void => {
        events.push(e);
      };
      for (let m = 0; m <= 24; m += 8) {
        session.onFix(fixAt(eastOf(m), 8, 90));
      }
      expect(calls).assertEqual(0);
      session.onFix(fixAt(eastOf(30, 80), 8, 180));
      expect(calls).assertEqual(0);
      session.onFix(fixAt(eastOf(30, 88), 8, 180));
      await session.idle();
      expect(calls).assertEqual(1);
      expect(state.stepCount).assertEqual(3);
      expect(events.filter((e: NavEvent) => e.kind === 'reroute').length).assertEqual(1);
      expect(events.filter((e: NavEvent) => e.kind === 'offroute').length).assertEqual(1);
    });

    it('a_demo_session_never_reroutes', 0, () => {
      let calls = 0;
      const session = new NavSession(new NavState(), straight(), straightSteps(), 'drive', true,
        async (fix: Fix, mode: string): Promise<Route | null> => {
          calls++;
          return null;
        },
        (r: Route): RouteStep[] => []);
      session.onFix(fixAt(eastOf(30, 80), 8, 180));
      session.onFix(fixAt(eastOf(30, 88), 8, 180));
      session.onFix(fixAt(eastOf(30, 96), 8, 180));
      expect(calls).assertEqual(0);
    });

    it('no_reroute_inside_the_destination_zone', 0, () => {
      let calls = 0;
      const session = new NavSession(new NavState(), straight(), straightSteps(), 'drive', false,
        async (fix: Fix, mode: string): Promise<Route | null> => {
          calls++;
          return null;
        },
        (r: Route): RouteStep[] => []);
      for (let m = 0; m <= 1900; m += 100) {
        session.onFix(fixAt(eastOf(m), 11, 90));
      }
      for (let k = 0; k < 4; k++) {
        session.onFix(fixAt(eastOf(1900, 80), 11, 180));
      }
      expect(calls).assertEqual(0);
    });

    it('arrival_by_25_m_along_the_route', 0, () => {
      const far = new NavSession(new NavState(), straight(), straightSteps(), 'drive', true, null, (r: Route): RouteStep[] => []);
      far.onFix(fixAt(eastOf(1950), 10, 90));
      expect(far.state.phase).assertEqual('driving');
      far.onFix(fixAt(eastOf(1976), 10, 90));
      expect(far.state.phase).assertEqual('arrived');
    });

    it('arrival_by_40_m_in_a_straight_line', 0, () => {
      // out 500 m, 30 m north, back: the end is 30 m from the start while 1030 m remain along the route
      const route = routeOf([eastOf(0), eastOf(500), eastOf(500, -30), eastOf(0, -30)], 90);
      const steps = [stepAt(0, 'depart', '', 'Head out on 1st Street', eastOf(0)), stepAt(1, 'arrive', '', 'Arrive at your destination', eastOf(0, -30))];
      const session = new NavSession(new NavState(), route, steps, 'drive', true, null, (r: Route): RouteStep[] => []);
      session.onFix(fixAt(eastOf(0), 10, 90));
      expect(session.state.phase).assertEqual('arrived');
    });

    it('arrival_when_stopped_within_50_m', 0, () => {
      const moving = new NavSession(new NavState(), straight(), straightSteps(), 'drive', true, null, (r: Route): RouteStep[] => []);
      moving.onFix(fixAt(eastOf(1955), 10, 90));
      expect(moving.state.phase).assertEqual('driving');
      const stopped = new NavSession(new NavState(), straight(), straightSteps(), 'drive', true, null, (r: Route): RouteStep[] => []);
      stopped.onFix(fixAt(eastOf(1955), 0, 90));
      expect(stopped.state.phase).assertEqual('arrived');
    });

    it('the_eta_is_pro_rated_and_falls_back_under_70_percent', 0, () => {
      const marks: number[] = [0, 300, 600];
      expect(etaSeconds(marks, [30, 30, 0], 60, 1, 150, 450)).assertEqual(45);
      const fallback = etaSeconds(marks, [10, 10, 0], 60, 1, 150, 450);
      expect(Math.abs(fallback - 450 / 13.4) < 0.001).assertTrue();
    });

    it('the_alert_bands', 0, () => {
      expect(nearBandM(5)).assertEqual(150);
      expect(nearBandM(20)).assertEqual(200);
      expect(nowBandM(5)).assertEqual(25);
      expect(nowBandM(20)).assertEqual(50);
      expect(nowBandM(100)).assertEqual(90);
      const session = new NavSession(new NavState(), turning(), turningSteps(), 'drive', true, null, (r: Route): RouteStep[] => []);
      const bands: string[] = [];
      for (let m = 0; m <= 296; m += 8) {
        const ev = session.onFix(fixAt(eastOf(m), 8, 90));
        ev.filter((e: NavEvent) => e.kind === 'alert').forEach((e: NavEvent) => {
          bands.push(`${e.band}_${e.side}`);
        });
      }
      expect(bands.join(',')).assertEqual('near_left,now_left');
    });

    it('the_phrases_and_the_then_rule', 0, () => {
      expect(phrase('turn', 'left', 'East 7th Street')).assertEqual('Turn left onto East 7th Street');
      expect(phrase('depart', '', 'Richards Boulevard')).assertEqual('Head out on Richards Boulevard');
      expect(phrase('arrive', '', '')).assertEqual('Arrive at your destination');
      expect(phrase('roundabout', 'right', 'Main Street', '', '', 2)).assertEqual('At the roundabout, take the 2nd exit onto Main Street');
      expect(phrase('continue', 'slight right', 'Elm Street')).assertEqual('Bear slight right onto Elm Street');
      expect(thenShown(400)).assertTrue();
      expect(thenShown(600)).assertFalse();
      expect(abbreviateRoad('Richards Boulevard')).assertEqual('Richards Blvd');
    });

    it('the_demos_pace', 0, () => {
      expect(demoTurnSpeed(70)).assertEqual(5);
      expect(demoTurnSpeed(40)).assertEqual(8);
      expect(demoTurnSpeed(120)).assertEqual(3);
      expect(demoPace(10000, 100)).assertEqual(38);
      expect(demoPace(100, 100)).assertEqual(4.5);
      const route = turning();
      const fixes = demoFixes(route, turningSteps());
      expect(fixes.length > 10).assertTrue();
      expect(fixes[0].speedMps).assertEqual(0);
      expect(fixes[2].speedMps).assertEqual(0);
      expect(fixes[0].lat).assertEqual(fixes[2].lat);
      expect(fixes[2].timeMs).assertEqual(2000);
      expect(fixes[fixes.length - 1].speedMps).assertEqual(0);
      let nearCorner = 99;
      for (let i = 0; i < fixes.length; i++) {
        const dx = (fixes[i].lng - (LNG0 + 300 / M_LNG)) * M_LNG;
        const dy = (fixes[i].lat - LAT) * M_LAT;
        if (Math.hypot(dx, dy) < 8) {
          nearCorner = Math.min(nearCorner, fixes[i].speedMps);
        }
      }
      expect(nearCorner <= 8).assertTrue();
    });

    it('a_50_km_demo_trace_is_built_fast', 0, () => {
      const pts: number[][] = [];
      for (let i = 0; i <= 5000; i++) {
        pts.push(eastOf(i * 10, (i % 2) * 3));
      }
      const long = routeOf(pts, 3600);
      const steps: RouteStep[] = [
        stepAt(0, 'depart', '', 'Head out on 1st Street', eastOf(0)),
        stepAt(1, 'arrive', '', 'Arrive at your destination', eastOf(50000)),
      ];
      const t0 = Date.now();
      const trace = new DemoTrace(long, steps);
      const first = trace.next();
      const startTook = Date.now() - t0;
      const fixes = demoFixes(long, steps);
      const took = Date.now() - t0;
      expect(first !== null).assertTrue();
      expect(fixes.length > 1000).assertTrue();
      expect(startTook < 100).assertTrue();
      expect(took < 200).assertTrue();
      // The session's setup and a fix at the far end stay fast too: the snap only scans its window.
      const t1 = Date.now();
      const session = new NavSession(new NavState(), long, steps, 'drive', true, null, (r: Route): RouteStep[] => []);
      session.onFix(fixAt(eastOf(25), 10, 90));
      expect(Date.now() - t1 < 100).assertTrue();
    });

    it('the_line_cursor_matches_pointAt', 0, () => {
      const line = new RouteLine(turning().lats, turning().lngs);
      const cursor = new LineCursor(line);
      for (let m = 0; m <= 620; m += 7) {
        const a = cursor.pointAt(m);
        const b = line.pointAt(m);
        expect(Math.abs(a[0] - b[0]) < 1e-9).assertTrue();
        expect(Math.abs(a[1] - b[1]) < 1e-9).assertTrue();
      }
      const back = cursor.pointAt(100);
      expect(Math.abs(back[1] - eastOf(100)[1]) < 1e-9).assertTrue();
    });

    it('the_lazy_trace_gives_the_same_fixes', 0, () => {
      const all = demoFixes(turning(), turningSteps());
      const trace = new DemoTrace(turning(), turningSteps());
      for (let i = 0; i < all.length; i++) {
        const f = trace.next();
        expect(f !== null).assertTrue();
        if (f !== null) {
          expect(f.timeMs).assertEqual(all[i].timeMs);
          expect(f.speedMps).assertEqual(all[i].speedMps);
        }
      }
      expect(trace.next() === null).assertTrue();
    });

    it('the_feedback_waveforms', 0, () => {
      expect(sineTones([880, 1319], [110, 160]).length).assertEqual(11907);
      expect(vibrationPattern('now', 'left').join(',')).assertEqual('0,240,160,240');
      expect(vibrationPattern('now', 'right').join(',')).assertEqual('0,110,90,110,90,110');
      expect(vibrationPattern('near', 'left').join(',')).assertEqual('0,90');
    });
  });
}
