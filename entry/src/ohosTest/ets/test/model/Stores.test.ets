import { afterEach, beforeAll, beforeEach, describe, expect, it } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import type { common } from '@kit.AbilityKit';
import { SettingsStore } from '../../../../main/ets/model/SettingsStore';
import { SavedStore } from '../../../../main/ets/model/SavedStore';
import { HistoryStore } from '../../../../main/ets/model/HistoryStore';
import { SearchStore } from '../../../../main/ets/model/SearchStore';
import { DirectionsStore } from '../../../../main/ets/model/DirectionsStore';
import { Place } from '../../../../main/ets/model/Place';
import { SavedPlace } from '../../../../main/ets/model/SavedPlace';
import { RecentPlace } from '../../../../main/ets/model/RecentPlace';
import { Res, decodePolyline } from '../../../../main/ets/model/Support';
import { osrmPhrase, parseNominatim, parseOsrm, parsePhoton, parseValhalla, ParsedRoute } from '../../../../main/ets/model/Parsers';

function place(name: string, lat: number, lng: number): Place {
  const p = new Place();
  p.id = `t_${name}`;
  p.name = name;
  p.lat = lat;
  p.lng = lng;
  p.address = 'Somewhere';
  return p;
}

export default function storesTest() {
  describe('Stores', () => {
    let context: common.Context;
    beforeAll(async () => {
      context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext().getApplicationContext();
      Res.init(context);
      await SettingsStore.getInstance().init(context);
      await SavedStore.getInstance().init(context);
      await HistoryStore.getInstance().init(context);
    });

    // ---- SettingsStore ----
    describe('SettingsStore', () => {
      let units = 'auto';
      let look = 'vela';
      beforeEach(() => {
        const s = SettingsStore.getInstance().get();
        units = s.units;
        look = s.mapLook;
      });
      afterEach(async () => {
        await SettingsStore.getInstance().setUnits(units);
        await SettingsStore.getInstance().setMapLook(look);
      });
      it('settings_formatDistance_metric', 0, async () => {
        const s = SettingsStore.getInstance();
        await s.setUnits('metric');
        expect(s.formatDistance(350)).assertEqual('350 m');
        expect(s.formatDistance(1234)).assertEqual('1.2 km');
      });
      it('settings_formatDistance_imperial', 0, async () => {
        const s = SettingsStore.getInstance();
        await s.setUnits('imperial');
        expect(s.formatDistance(1)).assertEqual('10 ft');
        expect(s.formatDistance(100)).assertEqual('350 ft');
        expect(s.formatDistance(644)).assertEqual('0.4 mi');
      });
      it('settings_formatDuration_rules', 0, () => {
        const s = SettingsStore.getInstance();
        expect(s.formatDuration(20)).assertEqual('<1 min');
        expect(s.formatDuration(720)).assertEqual('12 min');
        expect(s.formatDuration(3900)).assertEqual('1 h 5 min');
        expect(s.formatDuration(7200)).assertEqual('2 h');
      });
      it('settings_mapLook_persists_in_fresh_store', 0, async () => {
        await SettingsStore.getInstance().setMapLook('positron');
        const fresh = new SettingsStore();
        await fresh.init(context);
        expect(fresh.get().mapLook).assertEqual('positron');
      });
      it('settings_camera_saved_and_read_back', 0, async () => {
        const s = SettingsStore.getInstance();
        const before = s.lastCamera().toJSON();
        await s.saveCamera(37.5, -122.25, 12);
        const fresh = new SettingsStore();
        await fresh.init(context);
        expect(fresh.lastCamera().lat).assertClose(37.5, 0.0001);
        expect(fresh.lastCamera().saved).assertTrue();
        s.lastCamera().lat = before.lat;
      });
      it('settings_isDark_follows_theme', 0, () => {
        const s = SettingsStore.getInstance();
        const t = s.get().theme;
        s.get().theme = 'dark';
        expect(s.isDark(false)).assertTrue();
        s.get().theme = 'light';
        expect(s.isDark(true)).assertFalse();
        s.get().theme = 'system';
        expect(s.isDark(true)).assertTrue();
        s.get().theme = t;
      });
    });

    // ---- SavedStore ----
    describe('SavedStore', () => {
      let keep: string[] = [];
      beforeEach(() => {
        keep = SavedStore.getInstance().list().map((p: SavedPlace) => p.id);
      });
      afterEach(async () => {
        const st = SavedStore.getInstance();
        for (const p of st.list()) {
          if (keep.indexOf(p.id) < 0) {
            await st.remove(p.id);
          }
        }
      });
      it('saved_toggle_adds_and_removes', 0, async () => {
        const st = SavedStore.getInstance();
        const p = place('Test Park', 37.77, -122.42);
        expect(await st.toggleSave(p)).assertTrue();
        expect(st.isSaved(p)).assertTrue();
        expect(await st.toggleSave(p)).assertFalse();
        expect(st.isSaved(p)).assertFalse();
      });
      it('saved_match_within_30m_same_name', 0, async () => {
        const st = SavedStore.getInstance();
        await st.toggleSave(place('Test Cafe', 37.0, -122.0));
        expect(st.isSaved(place('Test Cafe', 37.0001, -122.0))).assertTrue();
        expect(st.isSaved(place('Test Cafe', 37.001, -122.0))).assertFalse();
        expect(st.isSaved(place('Other Cafe', 37.0, -122.0))).assertFalse();
      });
      it('saved_newest_first_and_persisted', 0, async () => {
        const st = SavedStore.getInstance();
        await st.toggleSave(place('Test A', 10, 10));
        await st.toggleSave(place('Test B', 20, 20));
        const fresh = new SavedStore();
        await fresh.init(context);
        const names = fresh.list().filter((p: SavedPlace) => p.name.indexOf('Test ') === 0).map((p: SavedPlace) => p.name);
        expect(names[0]).assertEqual('Test B');
        expect(names[1]).assertEqual('Test A');
      });
      it('saved_remove_unknown_id_does_nothing', 0, async () => {
        const st = SavedStore.getInstance();
        const n = st.list().length;
        await st.remove('nope');
        expect(st.list().length).assertEqual(n);
      });
      it('saved_home_set_and_clear', 0, async () => {
        const st = SavedStore.getInstance();
        const old = st.home();
        await st.setHome(place('Test Home', 1, 2));
        const fresh = new SavedStore();
        await fresh.init(context);
        expect(fresh.home()?.name).assertEqual('Test Home');
        expect(fresh.home()?.id).assertEqual('home');
        await st.clearHome();
        expect(st.home() === null).assertTrue();
        if (old !== null) {
          await st.setHome(SavedStore.getInstance().toPlace(old));
        }
      });
      it('saved_toPlace_registers_in_search', 0, () => {
        const s = new SavedPlace();
        s.id = 'sx1';
        s.name = 'Test X';
        const p = SavedStore.getInstance().toPlace(s);
        expect(p.source).assertEqual('saved');
        expect(SearchStore.getInstance().place('sx1')?.name).assertEqual('Test X');
      });
    });

    // ---- HistoryStore ----
    describe('HistoryStore', () => {
      let searches: string[] = [];
      let places: RecentPlace[] = [];
      beforeEach(() => {
        searches = HistoryStore.getInstance().recentSearches().map((s) => s.text);
        places = HistoryStore.getInstance().recentPlaces();
      });
      afterEach(async () => {
        const h = HistoryStore.getInstance();
        await h.clearAll();
        for (let i = searches.length - 1; i >= 0; i--) {
          await h.addSearch(searches[i]);
        }
        for (let i = places.length - 1; i >= 0; i--) {
          await h.addPlace(h.toPlace(places[i]));
        }
      });
      it('history_search_repeat_moves_to_top', 0, async () => {
        const h = HistoryStore.getInstance();
        await h.clearAll();
        await h.addSearch('one');
        await h.addSearch('two');
        await h.addSearch('  ONE ');
        const t = h.recentSearches().map((s) => s.text);
        expect(t.length).assertEqual(2);
        expect(t[0]).assertEqual('ONE');
        expect(t[1]).assertEqual('two');
      });
      it('history_empty_search_ignored_and_cut_to_8', 0, async () => {
        const h = HistoryStore.getInstance();
        await h.clearAll();
        await h.addSearch('   ');
        expect(h.recentSearches().length).assertEqual(0);
        for (let i = 0; i < 10; i++) {
          await h.addSearch(`q${i}`);
        }
        expect(h.recentSearches().length).assertEqual(8);
        expect(h.recentSearches()[0].text).assertEqual('q9');
      });
      it('history_places_same_name_within_30m_moved', 0, async () => {
        const h = HistoryStore.getInstance();
        await h.clearAll();
        await h.addPlace(place('Alpha', 5, 5));
        await h.addPlace(place('Beta', 6, 6));
        await h.addPlace(place('Alpha', 5.0001, 5));
        const n = h.recentPlaces().map((p) => p.name);
        expect(n.length).assertEqual(2);
        expect(n[0]).assertEqual('Alpha');
      });
      it('history_dropped_pin_needs_address', 0, async () => {
        const h = HistoryStore.getInstance();
        await h.clearAll();
        const d = SearchStore.getInstance().dropPin(1, 1);
        await h.addPlace(d);
        expect(h.recentPlaces().length).assertEqual(0);
        d.address = '1 Main Street';
        await h.addPlace(d);
        expect(h.recentPlaces().length).assertEqual(1);
      });
      it('history_persists_and_clears', 0, async () => {
        const h = HistoryStore.getInstance();
        await h.clearAll();
        await h.addSearch('keep me');
        const fresh = new HistoryStore();
        await fresh.init(context);
        expect(fresh.recentSearches()[0].text).assertEqual('keep me');
        await h.clearSearches();
        expect(h.recentSearches().length).assertEqual(0);
      });
    });

    // ---- SearchStore, DirectionsStore (memory) ----
    describe('SearchStore', () => {
      it('search_category_and_query_state', 0, () => {
        const s = SearchStore.getInstance();
        s.setCategory('coffee');
        expect(s.isCategory()).assertTrue();
        expect(s.categoryKind()).assertEqual('coffee');
        expect(s.query()).assertEqual('');
        s.setQuery('Davis');
        expect(s.isCategory()).assertFalse();
        expect(s.query()).assertEqual('Davis');
        expect(s.chipKinds().length).assertEqual(10);
        expect(s.categoryClasses('things_to_do').length).assertEqual(5);
      });
      it('search_unknown_place_is_null_and_dropPin', 0, () => {
        const s = SearchStore.getInstance();
        expect(s.place('zzz') === null).assertTrue();
        const d = s.dropPin(1.5, 2.5);
        expect(d.id).assertEqual('dropped');
        expect(d.source).assertEqual('dropped');
        expect(s.place('dropped')?.lat).assertClose(1.5, 0.0001);
      });
      it('search_short_text_has_no_suggestions', 0, async () => {
        expect((await SearchStore.getInstance().suggest('a')).length).assertEqual(0);
      });
      it('search_shareText_and_distance', 0, () => {
        const s = SearchStore.getInstance();
        const p = place('Spot', 10, 20);
        expect(s.shareText(p)).assertEqual('Spot\nSomewhere\nhttps://www.openstreetmap.org/?mlat=10.000000&mlon=20.000000#map=18/10.000000/20.000000');
        expect(s.distanceMeters(p)).assertEqual(-1);
        s.setUserLocation(10, 20.001);
        expect(s.distanceMeters(p)).assertClose(109.6, 1);
        expect(s.userLocationPlace()?.id).assertEqual('my_location');
      });
      it('search_pick_target_roundtrip', 0, () => {
        const s = SearchStore.getInstance();
        s.setPickTarget('home');
        expect(s.pickTarget()).assertEqual('home');
        s.setPickTarget('');
        expect(s.pickTarget()).assertEqual('');
      });
    });

    describe('DirectionsStore', () => {
      it('directions_swap_and_clear', 0, () => {
        const search = SearchStore.getInstance();
        const a = place('DA', 1, 1);
        const b = place('DB', 2, 2);
        search.remember(a);
        search.remember(b);
        const d = DirectionsStore.getInstance();
        d.clear();
        d.setFrom(a.id);
        d.setTo(b.id);
        d.swap();
        expect(d.from()?.name).assertEqual('DB');
        expect(d.to()?.name).assertEqual('DA');
        d.clear();
        expect(d.from() === null).assertTrue();
        expect(d.mode()).assertEqual('drive');
      });
      it('directions_no_routes_before_fetch', 0, () => {
        const d = DirectionsStore.getInstance();
        d.clear();
        expect(d.cached('drive').length).assertEqual(0);
        expect(d.modeDuration('walk')).assertEqual(-1);
        expect(d.selected() === null).assertTrue();
        expect(d.steps().length).assertEqual(0);
        d.select(3);
        expect(d.selectedIndex()).assertEqual(0);
      });
    });

    // ---- Parsers ----
    describe('Parsers', () => {
      it('polyline6_decodes_points', 0, () => {
        const d = decodePolyline('_p~iF~ps|U_ulLnnqC', 5);
        expect(d.lats.length).assertEqual(2);
        expect(d.lats[0]).assertClose(38.5, 0.000001);
        expect(d.lngs[0]).assertClose(-120.2, 0.000001);
        expect(d.lats[1]).assertClose(40.7, 0.000001);
        expect(d.lngs[1]).assertClose(-120.95, 0.000001);
      });
      it('photon_named_and_unnamed_features', 0, () => {
        const json = '{"features":[{"geometry":{"coordinates":[-122.48,37.77]},"properties":{"osm_type":"R","osm_id":1,"name":"Golden Gate Park","osm_value":"park","city":"San Francisco","state":"California","country":"United States"}},{"geometry":{"coordinates":[-122.4,37.8]},"properties":{"osm_type":"N","osm_id":2,"street":"Market Street","housenumber":"12","city":"San Francisco"}},{"geometry":{"coordinates":[1,2]},"properties":{"osm_type":"N","osm_id":3,"name":"Stop","osm_value":"bus_stop"}}]}';
        const ps = parsePhoton(json);
        expect(ps.length).assertEqual(3);
        expect(ps[0].name).assertEqual('Golden Gate Park');
        expect(ps[0].category).assertEqual('Park');
        expect(ps[0].address).assertEqual('San Francisco, California, United States');
        expect(ps[0].lat).assertClose(37.77, 0.00001);
        expect(ps[1].name).assertEqual('12 Market Street');
        expect(ps[1].category).assertEqual('Address');
        expect(ps[2].category).assertEqual('Bus stop');
      });
      it('nominatim_address_line_and_name', 0, () => {
        const r = parseNominatim('{"display_name":"X","address":{"house_number":"5","road":"Main St","town":"Davis","state":"California","postcode":"95616"}}');
        expect(r.address).assertEqual('5 Main St, Davis, California, 95616');
        expect(r.name).assertEqual('5 Main St');
        const r2 = parseNominatim('{"display_name":"Somewhere far","address":{}}');
        expect(r2.address).assertEqual('Somewhere far');
        expect(r2.name).assertEqual('');
      });
      it('osrm_phrases', 0, () => {
        expect(osrmPhrase('depart', '', 'The Embarcadero', '', 0)).assertEqual('Head out on The Embarcadero');
        expect(osrmPhrase('turn', 'left', 'C Street', '', 0)).assertEqual('Turn left onto C Street');
        expect(osrmPhrase('off ramp', 'right', '', 'Oakland', 0)).assertEqual('Take the exit toward Oakland');
        expect(osrmPhrase('roundabout', 'right', 'Main', '', 2)).assertEqual('At the roundabout, take the 2nd exit onto Main');
        expect(osrmPhrase('arrive', 'right', '', '', 0)).assertEqual('Your destination is on the right');
        expect(osrmPhrase('arrive', '', '', '', 0)).assertEqual('Arrive at your destination');
        expect(osrmPhrase('turn', 'straight', 'Mace Blvd', '', 0)).assertEqual('Continue onto Mace Blvd');
      });
      it('osrm_routes_steps_and_via', 0, () => {
        const json = '{"code":"Ok","routes":[{"duration":600,"distance":5000,"geometry":"_izlhA~rlgdF_{geC~ywl@","legs":[{"steps":[{"distance":300,"name":"Short Rd","maneuver":{"type":"depart","location":[-122.4,37.8]}},{"distance":4500,"name":"Long Ave","maneuver":{"type":"turn","modifier":"left","location":[-122.41,37.81]}},{"distance":0,"name":"","maneuver":{"type":"arrive","modifier":"left","location":[-122.5,37.9]}}]}]}]}';
        const rs: ParsedRoute[] = parseOsrm(json, 'drive');
        expect(rs.length).assertEqual(1);
        expect(rs[0].route.via).assertEqual('Long Ave');
        expect(rs[0].route.durationS).assertEqual(600);
        expect(rs[0].route.lats.length).assertLarger(0);
        expect(rs[0].steps.length).assertEqual(3);
        expect(rs[0].steps[0].instruction).assertEqual('Head out on Short Rd');
        expect(rs[0].steps[1].instruction).assertEqual('Turn left onto Long Ave');
        expect(rs[0].steps[2].instruction).assertEqual('Your destination is on the left');
        expect(rs[0].steps[0].lat).assertClose(37.8, 0.00001);
      });
      it('osrm_no_route_throws', 0, () => {
        let thrown = false;
        try {
          parseOsrm('{"code":"NoRoute","routes":[]}', 'drive');
        } catch (e) {
          thrown = true;
        }
        expect(thrown).assertTrue();
      });
      it('valhalla_trip_and_alternates', 0, () => {
        const trip = '{"legs":[{"shape":"_izlhA~rlgdF_{geC~ywl@","maneuvers":[{"instruction":"Drive north on Main St.","length":2.5,"type":1,"street_names":["Main St"],"begin_shape_index":0},{"instruction":"You have arrived.","length":0,"type":4,"begin_shape_index":1}]}],"summary":{"time":300,"length":2.5}}';
        const json = `{"trip":${trip},"alternates":[{"trip":${trip}}]}`;
        const rs = parseValhalla(json, 'drive');
        expect(rs.length).assertEqual(2);
        expect(rs[0].route.distanceM).assertClose(2500, 0.001);
        expect(rs[0].route.via).assertEqual('Main St');
        expect(rs[0].steps[1].maneuverType).assertEqual('arrive');
      });
    });
  });
}
