// Screen "Search": back arrow + text field on top; home/work, saved and recents when empty; Photon suggestions after 320 ms.
import { AppColors, Space, Type, Size } from '../theme/Theme';
import { IconButton, Icons, SectionHeader, TextButton } from '../kit/Kit';
import { SearchRow } from '../components/search/SearchRow';
import { SearchStore } from '../model/SearchStore';
import { SavedStore } from '../model/SavedStore';
import { HistoryStore } from '../model/HistoryStore';
import { DirectionsStore } from '../model/DirectionsStore';
import { SettingsStore } from '../model/SettingsStore';
import { Place } from '../model/Place';
import { Suggestion } from '../model/Suggestion';
import { SavedPlace } from '../model/SavedPlace';
import { RecentSearch } from '../model/RecentSearch';
import { RecentPlace } from '../model/RecentPlace';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { abilityAccessCtrl, Permissions } from '@kit.AbilityKit';
import type { common } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';

@ComponentV2
export struct SearchPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local query: string = '';
  @Local pickTarget: string = '';
  @Local suggestions: Suggestion[] = [];
  @Local offline: boolean = false;
  @Local saved: SavedPlace[] = [];
  @Local recentSearches: RecentSearch[] = [];
  @Local recentPlaces: RecentPlace[] = [];
  @Local home: SavedPlace | null = null;
  @Local work: SavedPlace | null = null;
  private timer: number = -1;
  private seq: number = 0;

  reload() {
    this.pickTarget = SearchStore.getInstance().pickTarget();
    const saved = SavedStore.getInstance();
    const hist = HistoryStore.getInstance();
    this.saved = saved.list().slice();
    this.home = saved.home();
    this.work = saved.work();
    this.recentSearches = hist.recentSearches().slice();
    this.recentPlaces = hist.recentPlaces().slice();
  }

  hintText(): Resource {
    if (this.pickTarget === 'home') {
      return $r('app.string.search_hint_home');
    }
    if (this.pickTarget === 'work') {
      return $r('app.string.search_hint_work');
    }
    return $r('app.string.search_hint');
  }

  focusField() {
    setTimeout(() => {
      this.getUIContext().getFocusController().requestFocus('search_input');
    }, 200);
  }

  onTyped(text: string) {
    this.query = text;
    if (this.timer >= 0) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
    this.seq++;
    if (text.trim().length < 2) {
      this.suggestions = [];
      this.offline = false;
      return;
    }
    this.timer = setTimeout(() => { this.runSuggest(); }, 320);
  }

  async runSuggest() {
    const mine = this.seq;
    const text = this.query.trim();
    try {
      const store = SearchStore.getInstance();
      const list = await store.suggest(text);
      if (mine !== this.seq) {
        return;
      }
      this.suggestions = list.slice();
      this.offline = store.lastSearchFailed();
    } catch (e) {
      hilog.error(0x0001, 'Search', 'suggest failed: %{public}s', JSON.stringify(e));
      this.offline = true;
      this.fail();
    }
  }

  fail() {
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.search_failed') });
  }

  async choose(place: Place) {
    const search = SearchStore.getInstance();
    search.remember(place);
    const target = search.pickTarget();
    if (target.length > 0) {
      try {
        if (target === 'from') {
          DirectionsStore.getInstance().setFrom(place.id);
        } else if (target === 'to') {
          DirectionsStore.getInstance().setTo(place.id);
        } else if (target === 'home') {
          await SavedStore.getInstance().setHome(place);
        } else if (target === 'work') {
          await SavedStore.getInstance().setWork(place);
        }
      } catch (e) {
        hilog.error(0x0001, 'Search', 'pick failed: %{public}s', JSON.stringify(e));
        this.fail();
        return;
      }
      search.setPickTarget('');
      this.getUIContext().getFocusController().clearFocus();
      this.pathStack.pop();
      return;
    }
    try {
      await HistoryStore.getInstance().addPlace(place);
      this.getUIContext().getFocusController().clearFocus();
      this.pathStack.replacePathByName('Place', place.id);
    } catch (e) {
      hilog.error(0x0001, 'Search', 'addPlace failed: %{public}s', JSON.stringify(e));
      this.fail();
    }
  }

  async chooseSuggestion(s: Suggestion) {
    const place = SearchStore.getInstance().place(s.placeId);
    if (place !== null) {
      await this.choose(place);
    }
  }

  async openResults(text: string) {
    const t = text.trim();
    if (t.length === 0) {
      return;
    }
    try {
      await HistoryStore.getInstance().addSearch(t);
      SearchStore.getInstance().setQuery(t);
      this.getUIContext().getFocusController().clearFocus();
      this.pathStack.replacePathByName('Results', '');
    } catch (e) {
      hilog.error(0x0001, 'Search', 'addSearch failed: %{public}s', JSON.stringify(e));
      this.fail();
    }
  }

  async pickYourLocation() {
    const search = SearchStore.getInstance();
    if (!search.hasUserLocation()) {
      try {
        const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
        const perms: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];
        const res = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(ctx, perms);
        if (res.authResults[0] !== 0) {
          this.noLocation();
          return;
        }
        const loc = await geoLocationManager.getCurrentLocation();
        search.setUserLocation(loc.latitude, loc.longitude);
      } catch (e) {
        hilog.error(0x0001, 'Search', 'location failed: %{public}s', JSON.stringify(e));
        this.noLocation();
        return;
      }
    }
    const me = search.userLocationPlace();
    if (me === null) {
      this.noLocation();
      return;
    }
    await this.choose(me);
  }

  noLocation() {
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.search_no_location') });
  }

  async openSaved(sp: SavedPlace) {
    await this.choose(SavedStore.getInstance().toPlace(sp));
  }

  homeWork(kind: string) {
    const sp = kind === 'home' ? this.home : this.work;
    if (sp !== null) {
      this.openSaved(sp);
    } else {
      SearchStore.getInstance().setPickTarget(kind);
      this.pickTarget = kind;
      this.focusField();
    }
  }

  placeLine(s: Suggestion): string {
    if (s.distanceM >= 0) {
      const d = SettingsStore.getInstance().formatDistance(s.distanceM);
      return s.address.length > 0 ? `${s.address} · ${d}` : d;
    }
    return s.address;
  }

  typed(): boolean {
    return this.query.trim().length >= 2;
  }

  allEmpty(): boolean {
    return this.saved.length === 0 && this.recentSearches.length === 0 && this.recentPlaces.length === 0;
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Row({ space: Space.s }) {
            IconButton({
              symbol: Icons.back,
              label: $r('app.string.search_close'),
              eid: 'search_back',
              onTap: () => {
                if (this.pickTarget.length > 0) {
                  SearchStore.getInstance().setPickTarget('');
                }
                this.getUIContext().getFocusController().clearFocus();
                this.pathStack.pop();
              }
            })
            TextInput({ text: this.query, placeholder: this.hintText() })
              .id('search_input')
              .layoutWeight(1)
              .height(Size.button)
              .fontSize(Type.body)
              .fontColor(AppColors.textPrimary)
              .placeholderColor(AppColors.textTertiary)
              .backgroundColor(AppColors.field)
              .enterKeyType(EnterKeyType.Search)
              .defaultFocus(true)
              .onChange((value: string) => { this.onTyped(value); })
              .onSubmit(() => {
                if (this.pickTarget.length === 0) {
                  this.openResults(this.query);
                }
              })
          }
          .width('100%')
          .padding({ left: Space.s, right: Space.l, top: Space.s, bottom: Space.s })

          Scroll() {
            Column() {
              if (this.typed()) {
                this.suggestionList()
              } else {
                this.idleList()
              }
            }
            .width('100%')
          }
          .id('search_list')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Search')
    .onReady(() => { this.reload(); })
    .onShown(() => {
      this.reload();
      this.focusField();
    })
    .onHidden(() => {
      if (SearchStore.getInstance().pickTarget().length > 0 && this.pathStack.size() <= 1) {
        SearchStore.getInstance().setPickTarget('');
      }
    })
  }

  @Builder
  suggestionList() {
    Column() {
      ForEach(this.suggestions, (s: Suggestion, index: number) => {
        SearchRow({
          symbol: Icons.location,
          title: s.name,
          subtitle: this.placeLine(s),
          eid: `suggestion_row_${index}`,
          titleId: `suggestion_name_${index}`,
          subtitleId: `suggestion_address_${index}`,
          trailing: Icons.forward,
          trailingId: `suggestion_fill_${index}`,
          trailingLabel: $r('app.string.search_put_in_box'),
          onTap: () => { this.chooseSuggestion(s); },
          onTrailing: () => { this.query = s.fillText; this.onTyped(s.fillText); }
        })
      }, (s: Suggestion, index: number) => `${index}_${s.placeId}_${s.name}_${s.address}_${s.distanceM}`)
      if (this.offline) {
        Text($r('app.string.search_offline'))
          .id('search_offline')
          .width('100%')
          .constraintSize({ minHeight: Size.row })
          .padding({ left: Space.l, right: Space.l })
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .onClick(() => { this.runSuggest(); })
      }
    }
    .width('100%')
  }

  @Builder
  idleList() {
    Column() {
      SearchRow({
        symbol: Icons.home,
        title: $r('app.string.search_home'),
        subtitle: this.home !== null ? this.homeSubtitle(this.home) : $r('app.string.search_set_home'),
        eid: 'search_home_row',
        subtitleId: 'search_home_subtitle',
        onTap: () => { this.homeWork('home'); }
      })
      SearchRow({
        symbol: Icons.work,
        title: $r('app.string.search_work'),
        subtitle: this.work !== null ? this.homeSubtitle(this.work) : $r('app.string.search_set_work'),
        eid: 'search_work_row',
        subtitleId: 'search_work_subtitle',
        onTap: () => { this.homeWork('work'); }
      })
      if (this.pickTarget === 'from') {
        SearchRow({
          symbol: Icons.location,
          title: $r('app.string.search_your_location'),
          eid: 'search_your_location',
          onTap: () => { this.pickYourLocation(); }
        })
      }
      if (this.saved.length > 0) {
        SectionHeader({ title: $r('app.string.search_section_saved') })
        ForEach(this.saved, (sp: SavedPlace, index: number) => {
          SearchRow({
            symbol: Icons.bookmark,
            title: sp.name,
            subtitle: sp.address,
            eid: `saved_place_row_${index}`,
            onTap: () => { this.openSaved(sp); }
          })
        }, (sp: SavedPlace, index: number) => `${index}_${sp.id}_${sp.name}`)
      }
      if (this.recentSearches.length > 0) {
        Row() {
          Column() {
            SectionHeader({ title: $r('app.string.search_section_recent_searches') })
          }
          .layoutWeight(1)
          .alignItems(HorizontalAlign.Start)
          TextButton({
            label: $r('app.string.search_clear_recent'),
            eid: 'clear_recent_searches',
            onTap: () => { this.clearSearches(); }
          })
        }
        .width('100%')
        .padding({ right: Space.s })
        ForEach(this.recentSearches, (rs: RecentSearch, index: number) => {
          SearchRow({
            symbol: Icons.clock,
            title: rs.text,
            eid: `recent_search_row_${index}`,
            titleId: `recent_search_${index}`,
            onTap: () => { this.openResults(rs.text); }
          })
        }, (rs: RecentSearch, index: number) => `${index}_${rs.text}_${rs.at}`)
      }
      if (this.recentPlaces.length > 0) {
        SectionHeader({ title: $r('app.string.search_section_recent') })
        ForEach(this.recentPlaces, (rp: RecentPlace, index: number) => {
          SearchRow({
            symbol: Icons.history,
            title: rp.name,
            subtitle: rp.address,
            eid: `recent_place_row_${index}`,
            onTap: () => { this.choose(HistoryStore.getInstance().toPlace(rp)); }
          })
        }, (rp: RecentPlace, index: number) => `${index}_${rp.id}_${rp.name}_${rp.at}`)
      }
      if (this.allEmpty()) {
        Text($r('app.string.search_empty_hint'))
          .id('search_empty_hint')
          .width('100%')
          .constraintSize({ minHeight: 24 })
          .padding({ left: Space.l + Size.icon + Space.m, right: Space.l, top: Space.l })
          .fontSize(Type.body)
          .fontColor(AppColors.textSecondary)
      }
    }
    .width('100%')
  }

  homeSubtitle(sp: SavedPlace): string {
    return sp.address.length > 0 ? `${sp.name}, ${sp.address}` : sp.name;
  }

  async clearSearches() {
    try {
      await HistoryStore.getInstance().clearSearches();
      this.recentSearches = HistoryStore.getInstance().recentSearches().slice();
    } catch (e) {
      hilog.error(0x0001, 'Search', 'clear failed: %{public}s', JSON.stringify(e));
      this.fail();
    }
  }
}
