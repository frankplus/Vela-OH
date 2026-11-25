// What stands in for the voice: a chime of two sine tones, the reroute earcon and Vela's vibration patterns.
import { audio } from '@kit.AudioKit';
import { vibrator } from '@kit.SensorServiceKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { sleep } from '../Support';
import { SettingsStore } from '../SettingsStore';

const TAG = 'VelaNav';
const DOMAIN = 0x0000;
const RATE = 44100;
export const EARCON_GAP_MS = 30000;

/** Sine tones one after the other as 16-bit mono PCM at 44.1 kHz, each with a short fade in and out. */
export function sineTones(freqsHz: number[], durationsMs: number[]): Int16Array {
  let total = 0;
  const counts: number[] = [];
  for (let i = 0; i < freqsHz.length; i++) {
    const n = Math.round(RATE * durationsMs[i] / 1000);
    counts.push(n);
    total += n;
  }
  const pcm = new Int16Array(total);
  let at = 0;
  for (let i = 0; i < freqsHz.length; i++) {
    const n = counts[i];
    const fade = Math.max(1, Math.min(Math.round(RATE * 0.008), Math.floor(n / 2)));
    for (let k = 0; k < n; k++) {
      const env = Math.min(1, k / fade, (n - 1 - k) / fade);
      pcm[at + k] = Math.round(Math.sin(2 * Math.PI * freqsHz[i] * k / RATE) * env * 0.35 * 32767);
    }
    at += n;
  }
  return pcm;
}

/** Haptics.kt's waveforms as [delay, on, off, on, ...] in ms: near is a tick, left two firm pulses, right three short ones, else one buzz. */
export function vibrationPattern(band: string, side: string): number[] {
  if (band === 'near') {
    return [0, 90];
  }
  if (side === 'left') {
    return [0, 240, 160, 240];
  }
  if (side === 'right') {
    return [0, 110, 90, 110, 90, 110];
  }
  return [0, 300];
}

/** The off-route buzz: three quick ticks then a long one. */
export const REROUTE_PATTERN: number[] = [0, 60, 60, 60, 60, 60, 90, 320];

export class NavFeedback {
  private busy: boolean = false;
  private lastEarconMs: number = -EARCON_GAP_MS;
  private timers: number[] = [];

  /** The two-tone chime of a band, unless alerts are muted; then the vibration, unless Vibrate on turns is off. */
  alert(band: string, side: string): void {
    const s = SettingsStore.getInstance().get();
    if (!s.navMuted) {
      this.play(sineTones([880, 1319], [110, 160]), 300);
    }
    if (s.vibrateOnTurns) {
      this.vibrate(vibrationPattern(band, side));
    }
  }

  /** The reroute earcon (659.25 Hz for 140 ms, then 440 Hz for 190 ms) at most once every 30 s, with its buzz. */
  reroute(nowMs: number): void {
    if (nowMs - this.lastEarconMs < EARCON_GAP_MS) {
      return;
    }
    this.lastEarconMs = nowMs;
    const s = SettingsStore.getInstance().get();
    if (!s.navMuted) {
      this.play(sineTones([659.25, 440], [140, 190]), 380);
    }
    if (s.vibrateOnTurns) {
      this.vibrate(REROUTE_PATTERN);
    }
  }

  stop(): void {
    for (let i = 0; i < this.timers.length; i++) {
      clearTimeout(this.timers[i]);
    }
    this.timers = [];
  }

  private vibrate(pattern: number[]): void {
    let at = pattern.length > 0 ? pattern[0] : 0;
    for (let i = 1; i < pattern.length; i++) {
      if (i % 2 === 1) {
        const duration = pattern[i];
        const id = setTimeout(() => {
          const effect: vibrator.VibrateTime = { type: 'time', duration: duration };
          const attr: vibrator.VibrateAttribute = { id: 0, usage: 'notification' };
          vibrator.startVibration(effect, attr).catch((e: Error) => {
            hilog.error(DOMAIN, TAG, 'vibration failed: %{public}s', e.message);
          });
        }, at);
        this.timers.push(id);
      }
      at += pattern[i];
    }
  }

  private play(pcm: Int16Array, durationMs: number): void {
    if (this.busy) {
      return;
    }
    this.busy = true;
    this.render(pcm, durationMs).catch((e: Error) => {
      hilog.error(DOMAIN, TAG, 'chime failed: %{public}s', e.message);
    }).finally(() => {
      this.busy = false;
    });
  }

  private async render(pcm: Int16Array, durationMs: number): Promise<void> {
    const options: audio.AudioRendererOptions = {
      streamInfo: {
        samplingRate: audio.AudioSamplingRate.SAMPLE_RATE_44100,
        channels: audio.AudioChannel.CHANNEL_1,
        sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
        encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW,
      },
      rendererInfo: {
        usage: audio.StreamUsage.STREAM_USAGE_NAVIGATION,
        rendererFlags: 0,
      },
    };
    const renderer = await audio.createAudioRenderer(options);
    try {
      await renderer.start();
      await renderer.write(pcm.buffer as ArrayBuffer);
      await sleep(durationMs + 60);
      await renderer.stop();
    } finally {
      await renderer.release();
    }
  }
}
