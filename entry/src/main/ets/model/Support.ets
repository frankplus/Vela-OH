// Helpers shared by the stores: resource texts by name, HTTP, geometry.
import type { common } from '@kit.AbilityKit';
import { http } from '@kit.NetworkKit';

export const USER_AGENT: string = 'VelaMaps-OpenHarmony (+https://github.com/PimpinPumpkin/Vela)';

/** Texts the data layer shows, looked up by name (works in the app and in the test HAP). */
export class Res {
  static context: common.Context | null = null;

  static init(context: common.Context): void {
    Res.context = context;
  }

  static get(name: string, ...args: (string | number)[]): string {
    const c = Res.context;
    if (c === null) {
      throw new Error('resources not ready');
    }
    return c.resourceManager.getStringByNameSync(name, ...args);
  }
}

export class HttpReply {
  code: number = 0;
  body: string = '';
}

/** One request, destroyed after use, 15 s timeouts, the app's User-Agent. */
export async function httpRequest(url: string, post: boolean, body: string, acceptLanguage: string = ''): Promise<HttpReply> {
  const req = http.createHttp();
  try {
    const h: Record<string, string> = {};
    h['User-Agent'] = USER_AGENT;
    if (acceptLanguage !== '') {
      h['Accept-Language'] = acceptLanguage;
    }
    if (post) {
      h['Content-Type'] = 'application/json';
    }
    const o: http.HttpRequestOptions = {
      method: post ? http.RequestMethod.POST : http.RequestMethod.GET,
      header: h,
      connectTimeout: 15000,
      readTimeout: 15000,
      expectDataType: http.HttpDataType.STRING,
    };
    if (post) {
      o.extraData = body;
    }
    const res = await req.request(url, o);
    const r = new HttpReply();
    r.code = res.responseCode;
    r.body = typeof res.result === 'string' ? res.result : '';
    return r;
  } finally {
    req.destroy();
  }
}

export function sleep(ms: number): Promise<void> {
  return new Promise<void>((resolve: () => void) => {
    setTimeout(() => {
      resolve();
    }, ms);
  });
}

/** Great-circle distance in meters. */
export function haversine(lat1: number, lng1: number, lat2: number, lng2: number): number {
  const r = 6371008.8;
  const p1 = lat1 * Math.PI / 180;
  const p2 = lat2 * Math.PI / 180;
  const dp = (lat2 - lat1) * Math.PI / 180;
  const dl = (lng2 - lng1) * Math.PI / 180;
  const a = Math.sin(dp / 2) * Math.sin(dp / 2) + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) * Math.sin(dl / 2);
  return 2 * r * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

/** Great-circle distance in meters (haversine). */
export function distanceM(aLat: number, aLng: number, bLat: number, bLng: number): number {
  return haversine(aLat, aLng, bLat, bLng);
}

/** Decodes a polyline of the given precision (6 for polyline6) into [lat, lng] pairs: lats and lngs. */
export class Decoded {
  lats: number[] = [];
  lngs: number[] = [];
}

export function decodePolyline(text: string, precision: number = 6): Decoded {
  const out = new Decoded();
  const factor = Math.pow(10, precision);
  let index = 0;
  let lat = 0;
  let lng = 0;
  while (index < text.length) {
    let result = 0;
    let shift = 0;
    let b = 0;
    do {
      b = text.charCodeAt(index++) - 63;
      result += (b & 0x1f) * Math.pow(2, shift);
      shift += 5;
    } while (b >= 0x20 && index < text.length);
    lat += (result % 2 === 1) ? -(Math.floor(result / 2) + 1) : Math.floor(result / 2);
    result = 0;
    shift = 0;
    do {
      b = text.charCodeAt(index++) - 63;
      result += (b & 0x1f) * Math.pow(2, shift);
      shift += 5;
    } while (b >= 0x20 && index < text.length);
    lng += (result % 2 === 1) ? -(Math.floor(result / 2) + 1) : Math.floor(result / 2);
    out.lats.push(lat / factor);
    out.lngs.push(lng / factor);
  }
  return out;
}
