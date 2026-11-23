import { describe, it, expect } from '@ohos/hypium';
import { rotationTurn, UserMoveTracker, wrapDegrees } from '../../../../../main/ets/map/MapLogic';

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
  });
}
