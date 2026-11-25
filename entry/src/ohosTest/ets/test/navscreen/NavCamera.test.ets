import { describe, it, expect } from '@ohos/hypium';
import {
  arrowRotation, carTopPadding, easeBearing, followTilt, followZoom, normalizeDeg, shortestTurn, tiltRamp,
} from '../../../../main/ets/components/nav/NavCamera';

function near(a: number, b: number): boolean {
  return Math.abs(a - b) < 1e-9;
}

export default function navCameraTest() {
  describe('NavCameraTest', () => {
    it('zoom_is_18_5_at_rest_and_15_8_at_30_mps', 0, () => {
      expect(near(followZoom(0), 18.5)).assertTrue();
      expect(near(followZoom(30), 15.8)).assertTrue();
      expect(near(followZoom(15), 17.15)).assertTrue();
    });
    it('zoom_clamps_speed', 0, () => {
      expect(near(followZoom(80), 15.8)).assertTrue();
      expect(near(followZoom(-5), 18.5)).assertTrue();
    });
    it('tilt_full_close_flat_far_linear_between', 0, () => {
      expect(followTilt(true, 17)).assertEqual(55);
      expect(followTilt(true, 15)).assertEqual(55);
      expect(followTilt(true, 12.5)).assertEqual(0);
      expect(followTilt(true, 10)).assertEqual(0);
      expect(near(followTilt(true, 13.75), 27.5)).assertTrue();
    });
    it('tilt_is_flat_north_up', 0, () => {
      expect(followTilt(false, 18)).assertEqual(0);
    });
    it('bearing_turns_the_short_way', 0, () => {
      expect(shortestTurn(350, 10)).assertEqual(20);
      expect(shortestTurn(10, 350)).assertEqual(-20);
      expect(near(easeBearing(350, 10, 0.5), 0)).assertTrue();
      expect(normalizeDeg(-90)).assertEqual(270);
    });
    it('car_sits_72_5_percent_down', 0, () => {
      expect(near(carTopPadding(1000), 450)).assertTrue();
    });
    it('arrow_rotates_by_heading_minus_bearing', 0, () => {
      expect(arrowRotation(90, 90)).assertEqual(0);
      expect(arrowRotation(10, 20)).assertEqual(350);
    });
    it('tilt_ramp_goes_to_one_in_three_seconds', 0, () => {
      expect(tiltRamp(0)).assertEqual(0);
      expect(near(tiltRamp(1500), 0.5)).assertTrue();
      expect(tiltRamp(9000)).assertEqual(1);
    });
  });
}
