// The Want that shares a route's text: the text travels in the parameter ohos.extra.text, as Place's share does.
import type { Want } from '@kit.AbilityKit';

export const SHARE_ACTION: string = 'ohos.want.action.sendData';
export const SHARE_TEXT_KEY: string = 'ohos.extra.text';

export function buildShareWant(text: string): Want {
  const params: Record<string, string> = {};
  params[SHARE_TEXT_KEY] = text;
  const want: Want = {
    action: SHARE_ACTION,
    type: 'text/plain',
    parameters: params
  };
  return want;
}
