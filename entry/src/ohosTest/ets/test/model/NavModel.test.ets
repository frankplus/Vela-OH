import { beforeAll, describe, expect, it } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { i18n } from '@kit.LocalizationKit';
import type { common } from '@kit.AbilityKit';
import { SettingsStore } from '../../../../main/ets/model/SettingsStore';
import { SearchStore } from '../../../../main/ets/model/SearchStore';
import { osrmRerouteUrl } from '../../../../main/ets/model/DirectionsStore';
import { Place } from '../../../../main/ets/model/Place';
import { Res, distanceM } from '../../../../main/ets/model/Support';
import { Fix, LocationSource } from '../../../../main/ets/model/location/LocationSource';
import { AppSettings } from '../../../../main/ets/model/AppSettings';

function fixOf(speed: number, accuracy: number, heading: number): Fix {
  return new Fix(37.79, -122.39, accuracy, speed, heading, 1000, 'gps');
}

function dest(): Place {
  const p = new Place();
  p.lat = 37.77;
  p.lng = -122.42;
  return p;
}

export default function navModelTest() {
  describe('NavModel', () => {
    let context: common.Context;
    beforeAll(async () => {
      context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext().getApplicationContext();
      Res.init(context);
      await SettingsStore.getInstance().init(context);
      await SearchStore.getInstance().init(context);
    });

    it('nav_settings_defaults', 0, () => {
      const s = new AppSettings();
      expect(s.keepScreenOn).assertEqual(true);
      expect(s.confirmEndNav).assertEqual(false);
      expect(s.vibrateOnTurns).assertEqual(true);
      expect(s.showSpeed).assertEqual(true);
      expect(s.demoDrive).assertEqual(false);
      expect(s.demoSpeed).assertEqual(1);
      expect(s.simLocation).assertEqual(false);
      expect(s.navMuted).assertEqual(false);
    });

    it('nav_settings_persist', 0, async () => {
      const first = SettingsStore.getInstance();
      await first.setConfirmEndNav(true);
      await first.setDemoSpeed(10);
      await first.setSimLocation(true, 38.5, -121.7);
      await first.setNavMuted(true);
      await first.setKeepScreenOn(false);
      const second = new SettingsStore();
      await second.init(context);
      const fresh = second.get();
      expect(fresh.confirmEndNav).assertEqual(true);
      expect(fresh.demoSpeed).assertEqual(10);
      expect(fresh.simLocation).assertEqual(true);
      expect(fresh.simLat).assertEqual(38.5);
      expect(fresh.simLng).assertEqual(-121.7);
      expect(fresh.navMuted).assertEqual(true);
      expect(fresh.keepScreenOn).assertEqual(false);
      await first.setConfirmEndNav(false);
      await first.setDemoSpeed(1);
      await first.setSimLocation(false, 0, 0);
      await first.setNavMuted(false);
      await first.setKeepScreenOn(true);
    });

    it('nav_demo_speed_refuses_3', 0, async () => {
      const st = SettingsStore.getInstance();
      await st.setDemoSpeed(4);
      await st.setDemoSpeed(3);
      expect(st.get().demoSpeed).assertEqual(4);
      expect(st.demoSpeedName(4)).assertEqual('4×');
      await st.setDemoSpeed(1);
    });

    it('nav_format_speed', 0, async () => {
      const st = SettingsStore.getInstance();
      const units = st.get().units;
      await st.setUnits('imperial');
      expect(st.formatSpeed(13.4)).assertEqual('30 mph');
      await st.setUnits('metric');
      expect(st.formatSpeed(13.4)).assertEqual('48 km/h');
      await st.setUnits(units);
    });

    it('nav_format_clock', 0, () => {
      const t = new Date(2024, 0, 1, 12, 26).getTime();
      const text = SettingsStore.getInstance().formatClock(t);
      expect(text).assertEqual(i18n.System.is24HourClock() ? '12:26' : '12:26 PM');
      const t2 = new Date(2024, 0, 1, 0, 5).getTime();
      expect(SettingsStore.getInstance().formatClock(t2)).assertEqual(i18n.System.is24HourClock() ? '00:05' : '12:05 AM');
    });

    it('nav_reroute_url_with_bearings', 0, () => {
      const url = osrmRerouteUrl('drive', fixOf(10, 8, 92.4), dest());
      expect(url.indexOf('routed-car/route/v1/driving/-122.39,37.79;-122.42,37.77') > 0).assertEqual(true);
      expect(url.indexOf('bearings=92,65;') > 0).assertEqual(true);
    });

    it('nav_reroute_url_without_bearings', 0, () => {
      expect(osrmRerouteUrl('drive', fixOf(2, 8, 92.4), dest()).indexOf('bearings')).assertEqual(-1);
      expect(osrmRerouteUrl('drive', fixOf(10, 40, 92.4), dest()).indexOf('bearings')).assertEqual(-1);
    });

    it('nav_distance_m', 0, () => {
      const d = distanceM(0, 0, 0, 1);
      expect(Math.abs(d - 111195) < 100).assertEqual(true);
    });

    it('nav_simulated_fix', 0, () => {
      const src = LocationSource.getInstance();
      src.setSimulated(true, 38.54, -121.74);
      const f = src.lastFix();
      src.setSimulated(false, 0, 0);
      expect(f !== null).assertEqual(true);
      expect(f!.accuracyM).assertEqual(5);
      expect(f!.source).assertEqual('sim');
      expect(SearchStore.getInstance().hasUserLocation()).assertEqual(true);
    });
  });
}
