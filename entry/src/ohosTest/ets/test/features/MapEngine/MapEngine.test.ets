import { describe, it, expect } from '@ohos/hypium';
import {
  classifyTwoFinger, distanceMeters, LatLngPoint, rotationTurn, splitPolyline, tiltDelta, tiltedPitch, TwoFinger,
  UserMoveTracker, wrapDegrees,
} from '../../../../../main/ets/map/MapLogic';

export default function mapEngineTest() {
  describe('MapEngineTest', () => {
    it('wrapDegrees_wraps_to_half_turn', 0, () => {
      expect(wrapDegrees(190)).assertEqual(-170);
      expect(wrapDegrees(-190)).assertEqual(170);
      expect(wrapDegrees(30)).assertEqual(30);
    });
    it('rotationTurn_follows_fingers_when_enabled', 0, () => {
      expect(rotationTurn(true, 40, 10)).assertEqual(-30);
    });
    it('rotationTurn_is_zero_when_keep_north_up', 0, () => {
      expect(rotationTurn(false, 40, 10)).assertEqual(0);
    });
    it('userMove_reported_once_until_idle', 0, () => {
      const t = new UserMoveTracker();
      expect(t.byUser).assertFalse();
      expect(t.mark()).assertTrue();
      expect(t.mark()).assertFalse();
      expect(t.byUser).assertTrue();
      expect(t.idle()).assertTrue();
      expect(t.byUser).assertFalse();
      expect(t.mark()).assertTrue();
    });
    it('idle_without_user_move_is_code_move', 0, () => {
      const t = new UserMoveTracker();
      expect(t.idle()).assertFalse();
    });
    it('tilt_100vp_upward_drag_from_flat_gives_30_degrees', 0, () => {
      expect(Math.abs(tiltDelta(0, -100) - 30) < 1e-9).assertTrue();
      expect(Math.abs(tiltedPitch(0, -100) - 30) < 1e-9).assertTrue();
    });
    it('tilt_never_over_60_nor_under_0', 0, () => {
      expect(tiltedPitch(50, -1000)).assertEqual(60);
      expect(tiltDelta(50, -1000)).assertEqual(10);
      expect(tiltedPitch(10, 1000)).assertEqual(0);
      expect(tiltDelta(10, 1000)).assertEqual(-10);
    });
    it('two_fingers_up_together_are_a_tilt', 0, () => {
      const start: TwoFinger = { x1: 100, y1: 500, x2: 300, y2: 500 };
      const cur: TwoFinger = { x1: 100, y1: 470, x2: 300, y2: 468 };
      expect(classifyTwoFinger(start, cur)).assertEqual('tilt');
    });
    it('a_pinch_is_not_a_tilt', 0, () => {
      const start: TwoFinger = { x1: 100, y1: 500, x2: 300, y2: 500 };
      const cur: TwoFinger = { x1: 60, y1: 500, x2: 340, y2: 500 };
      expect(classifyTwoFinger(start, cur)).not().assertEqual('tilt');
      expect(classifyTwoFinger(start, cur)).assertEqual('other');
    });
    it('a_turn_is_not_a_tilt_and_a_small_move_is_pending', 0, () => {
      const start: TwoFinger = { x1: 100, y1: 500, x2: 300, y2: 500 };
      const turn: TwoFinger = { x1: 100, y1: 530, x2: 300, y2: 470 };
      expect(classifyTwoFinger(start, turn)).not().assertEqual('tilt');
      const small: TwoFinger = { x1: 100, y1: 497, x2: 300, y2: 497 };
      expect(classifyTwoFinger(start, small)).assertEqual('pending');
    });
    it('polyline_split_at_a_vertex_distance_gives_two_parts', 0, () => {
      const line: LatLngPoint[] = [{ lat: 0, lng: 0 }, { lat: 0, lng: 0.01 }, { lat: 0, lng: 0.02 }];
      const seg = distanceMeters(line[0], line[1]);
      const s = splitPolyline(line, seg);
      expect(s.done.length).assertEqual(2);
      expect(s.ahead.length).assertEqual(2);
      expect(s.ahead[0].lng).assertEqual(0.01);
    });
    it('polyline_split_inside_a_segment_shares_the_split_point', 0, () => {
      const line: LatLngPoint[] = [{ lat: 0, lng: 0 }, { lat: 0, lng: 0.01 }, { lat: 0, lng: 0.02 }];
      const s = splitPolyline(line, distanceMeters(line[0], line[1]) * 1.5);
      expect(s.done.length).assertEqual(3);
      expect(s.ahead.length).assertEqual(2);
      expect(Math.abs(s.done[2].lng - 0.015) < 1e-9).assertTrue();
      expect(s.ahead[0].lng).assertEqual(s.done[2].lng);
    });
    it('polyline_split_at_the_ends', 0, () => {
      const line: LatLngPoint[] = [{ lat: 0, lng: 0 }, { lat: 0, lng: 0.01 }];
      expect(splitPolyline(line, 0).done.length).assertEqual(0);
      expect(splitPolyline(line, 0).ahead.length).assertEqual(2);
      expect(splitPolyline(line, 1e9).ahead.length).assertEqual(0);
      expect(splitPolyline(line, 1e9).done.length).assertEqual(2);
    });
  });
}
