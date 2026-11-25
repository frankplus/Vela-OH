import { describe, expect, it } from '@ohos/hypium';
import { buildShareWant } from '../../../../main/ets/components/directions/ShareWant';

export default function directionsTest() {
  describe('Directions', () => {
    it('share_want_carries_text', 0, () => {
      const want = buildShareWant('Ferry Building');
      expect(want.action).assertEqual('ohos.want.action.sendData');
      expect(want.type).assertEqual('text/plain');
      const params = want.parameters as Record<string, string>;
      expect(params['ohos.extra.text']).assertEqual('Ferry Building');
    });
  });
}
