// Screen "Results": a panel over the map with the results of SearchStore.runQuery(), pins on the map.
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { IconButton, Icons, TextButton } from '../kit/Kit';
import { SearchStore } from '../model/SearchStore';
import { SettingsStore } from '../model/SettingsStore';
import { Place } from '../model/Place';
import { VelaMap, MapPin, MapTap, CameraState, MapListener, GeoPoint } from '../map/VelaMap';
import { ResultCard } from '../components/results/ResultCard';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { uiObserver } from '@kit.ArkUI';

/** Below this zoom (a region or wider) a category is not searched: the basemap carries places from zoom 14. */
const CATEGORY_MIN_ZOOM: number = 9;

@ComponentV2
export struct ResultsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local places: Place[] = [];
  @Local loading: boolean = true;
  @Local failed: boolean = false;
  @Local showArea: boolean = false;
  @Local panelHeight: number = 0;
  @Local titleText: ResourceStr = '';
  @Local queryText: string = '';
  private store: SearchStore = SearchStore.getInstance();
  private settings: SettingsStore = SettingsStore.getInstance();
  private map: VelaMap = VelaMap.shared();
  private quietUntil: number = 0;
  private ready: boolean = false;
  private userMoved: boolean = false;
  @Local covered: boolean = false;
  // A category from a world or continent view (a fresh install opens on the whole world) would jump to
  // street zoom over an arbitrary point, a blank stretch of land with no places: such a view is left as it
  // is, drawn, and the panel asks to zoom in instead.
  @Local zoomedOut: boolean = false;
  private destId: string = '';
  private switchListener: (info: uiObserver.NavDestinationSwitchInfo) => void =
    (info: uiObserver.NavDestinationSwitchInfo) => { this.onSwitch(info); };
  private listener: MapListener = {
    onCameraMoveByUser: () => { this.userMoved = true; },
    onCameraIdle: (camera: CameraState) => { this.onIdle(camera); }
  };

  aboutToAppear(): void {
    this.map.addListener(this.listener);
    this.getUIContext().getUIObserver().on('navDestinationSwitch', this.switchListener);
  }

  aboutToDisappear(): void {
    this.map.removeListener(this.listener);
    this.getUIContext().getUIObserver().off('navDestinationSwitch', this.switchListener);
  }

  private myDestId(): string {
    if (this.destId.length === 0) {
      const info: NavDestinationInfo | undefined = this.queryNavDestinationInfo();
      if (info !== undefined) {
        this.destId = info.navDestinationId;
      }
    }
    return this.destId;
  }

  // A dialog-mode destination gets no onHidden when another one is pushed above it:
  // the panel is hidden whenever Results is not the top of the stack.
  private onSwitch(info: uiObserver.NavDestinationSwitchInfo): void {
    const to: Object = info.to as Object;
    let top = false;
    if (typeof to !== 'string') {
      const dest = to as uiObserver.NavDestinationInfo;
      const mine = this.myDestId();
      top = mine.length > 0 ? dest.navDestinationId === mine : dest.name.toString() === 'Results';
    }
    const wasCovered = this.covered;
    this.covered = !top;
    if (top && wasCovered) {
      this.redraw();
    }
  }

  private redraw(): void {
    if (this.ready && !this.loading && !this.failed) {
      this.places = this.zoomedOut ? [] : this.store.results();
      this.applyPins(false);
    }
  }

  private clearMap(): void {
    this.map.setPins([]);
    this.map.setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
  }

  private onIdle(camera: CameraState): void {
    if (this.userMoved && this.ready && !this.loading && Date.now() > this.quietUntil) {
      this.showArea = true;
    }
    this.userMoved = false;
  }

  private open(id: string): void {
    this.pathStack.pushPathByName('Place', id);
  }

  private applyPins(fit: boolean): void {
    const pins: MapPin[] = [];
    const points: GeoPoint[] = [];
    for (const p of this.places) {
      pins.push({ id: p.id, lat: p.lat, lng: p.lng, title: p.name, kind: 'result', selected: false });
      points.push({ lat: p.lat, lng: p.lng });
    }
    this.map.setPins(pins);
    hilog.info(0x0001, 'VelaResults', 'pins n=%{public}d', pins.length);
    this.map.setInsets({ top: 0, bottom: this.panelHeight, left: 0, right: 0 });
    if (fit && points.length > 0) {
      this.quietUntil = Date.now() + 3000;
      this.frame(points);
    }
  }

  private dist(a: GeoPoint, b: GeoPoint): number {
    const r: number = Math.PI / 180;
    const dLat: number = (b.lat - a.lat) * r;
    const dLng: number = (b.lng - a.lng) * r;
    const h: number = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
    return 12742000 * Math.asin(Math.min(1, Math.sqrt(h)));
  }

  private median(v: number[]): number {
    const s: number[] = v.slice().sort((x: number, y: number) => x - y);
    const n: number = s.length;
    return n % 2 === 1 ? s[(n - 1) / 2] : (s[n / 2 - 1] + s[n / 2]) / 2;
  }

  private frame(points: GeoPoint[]): void {
    const first: Place = this.places[0];
    const cat: string = first.category.toLowerCase();
    const areas: string[] = ['city', 'town', 'state', 'postcode', 'county', 'country', 'district', 'municipality'];
    if (this.store.query().length > 0 && areas.indexOf(cat) >= 0) {
      this.map.flyTo({ lat: first.lat, lng: first.lng }, cat === 'city' || cat === 'town' ? 12 : (cat === 'postcode' ? 13 : 7));
      return;
    }
    const lead: GeoPoint[] = points.slice(0, 10);
    const centre: GeoPoint = {
      lat: this.median(lead.map((p: GeoPoint) => p.lat)),
      lng: this.median(lead.map((p: GeoPoint) => p.lng))
    };
    const ds: number[] = lead.map((p: GeoPoint) => this.dist(centre, p));
    const limit: number = Math.max(4 * this.median(ds), 40000);
    const kept: GeoPoint[] = [];
    for (let i = 0; i < lead.length; i++) {
      if (ds[i] <= limit) {
        kept.push(lead[i]);
      }
    }
    if (kept.length === 0) {
      return;
    }
    if (kept.length === 1) {
      this.map.flyTo(kept[0], 15);
    } else {
      this.map.fitPoints(kept, 16);
    }
  }

  private async load(fit: boolean): Promise<void> {
    this.loading = true;
    this.failed = false;
    this.showArea = false;
    this.queryText = this.store.query();
    if (this.store.isCategory()) {
      const label: Resource = this.store.categoryLabel(this.store.categoryKind());
      this.titleText = label;
      this.queryText = this.getUIContext().getHostContext()?.resourceManager.getStringSync(label) ?? '';
    } else {
      this.titleText = this.queryText;
    }
    this.zoomedOut = false;
    try {
      await this.mapReady();
      if (this.store.isCategory() && this.map.camera.zoom < CATEGORY_MIN_ZOOM) {
        this.zoomedOut = true;
        this.places = [];
      } else {
        this.places = await this.store.runQuery();
      }
      this.applyPins(fit);
    } catch (e) {
      hilog.error(0x0001, 'VelaResults', 'query failed: %{public}s', JSON.stringify(e));
      this.failed = true;
      this.places = [];
    }
    this.loading = false;
    this.quietUntil = Date.now() + 3000;
    this.ready = true;
  }

  // The map's engine comes up after launch: a chip tapped at once waits for it (at most 10 s), so the
  // query reads drawn tiles and the panel opens over a drawn map.
  private async mapReady(): Promise<void> {
    for (let i = 0; i < 40 && this.map.handle === undefined; i++) {
      await new Promise<void>((resolve: (value: void) => void) => {
        setTimeout(() => { resolve(); }, 250);
      });
    }
  }

  private distanceText(p: Place): string {
    const d: number = this.store.distanceMeters(p);
    return d >= 0 ? this.settings.formatDistance(d) : '';
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          Column() {
            if (this.showArea || (!this.loading && !this.failed && !this.zoomedOut && this.places.length === 0)) {
              Button($r('app.string.results_search_this_area'))
                .id('search_this_area')
                .fontSize(Type.body)
                .fontColor(AppColors.brand)
                .backgroundColor(AppColors.surface)
                .height(Size.tap)
                .borderRadius(Radius.pill)
                .shadow({ radius: 6, color: AppColors.scrim })
                .margin({ bottom: Space.xl })
                .onClick(() => { this.load(false); })
            }
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.End)
          .hitTestBehavior(HitTestMode.Transparent)
          Column() {
            Row() {
              Text(this.titleText)
                .id('results_title')
                .fontSize(Type.subtitle)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppColors.textPrimary)
                .layoutWeight(1)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .constraintSize({ minHeight: 24 })
              IconButton({
                symbol: Icons.close, label: $r('app.string.results_close_label'), eid: 'results_close',
                onTap: () => { this.clearMap(); this.pathStack.pop(); }
              })
            }
            .width('100%')
            .padding({ left: Space.l, right: Space.s, top: Space.s })
            if (this.loading) {
              Row({ space: Space.m }) {
                LoadingProgress().id('results_loading').width(Size.icon).height(Size.icon).color(AppColors.brand)
                Text($r('app.string.results_loading_label')).fontSize(Type.body).fontColor(AppColors.textSecondary)
              }
              .padding(Space.l)
            } else if (this.failed) {
              Column({ space: Space.s }) {
                Text($r('app.string.results_error_text'))
                  .id('results_error')
                  .fontSize(Type.body)
                  .fontColor(AppColors.textPrimary)
                  .width('100%')
                  .constraintSize({ minHeight: 24 })
                TextButton({
                  label: $r('app.string.results_retry_label'), eid: 'results_retry',
                  onTap: () => { this.load(true); }
                })
              }
              .alignItems(HorizontalAlign.Start)
              .padding(Space.l)
              .width('100%')
            } else if (this.places.length === 0) {
              Column({ space: Space.s }) {
                SymbolGlyph(Icons.search)
                  .fontSize(Size.icon)
                  .fontColor([AppColors.textSecondary])
                Text($r('app.string.results_empty_text', this.queryText))
                  .id('results_empty')
                  .fontSize(Type.subtitle)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppColors.textPrimary)
                  .textAlign(TextAlign.Center)
                  .width('100%')
                  .constraintSize({ minHeight: 24 })
                Text(this.zoomedOut ? $r('app.string.results_zoom_hint') : $r('app.string.results_empty_hint'))
                  .fontSize(Type.body)
                  .fontColor(AppColors.textSecondary)
                  .textAlign(TextAlign.Center)
                  .width('100%')
              }
              .width('100%')
              .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.xl })
            } else {
              List({ space: Space.s }) {
                Repeat<Place>(this.places)
                  .each((ri: RepeatItem<Place>) => {
                    ListItem() {
                      ResultCard({
                        index: ri.index,
                        name: ri.item.name,
                        category: ri.item.category,
                        distance: this.distanceText(ri.item),
                        address: ri.item.address,
                        onTap: () => { this.open(ri.item.id); }
                      })
                    }
                  })
                  .key((item: Place) => `${item.id}_${item.name}`)
                  .virtualScroll()
              }
              .id('results_list')
              .width('100%')
              .layoutWeight(1)
              .padding({ left: Space.l, right: Space.l, bottom: Space.l })
            }
          }
          .width('100%')
          .constraintSize({
            minHeight: (this.loading || this.failed || this.places.length === 0) ? 0 : '50%',
            maxHeight: '50%'
          })
          .justifyContent(FlexAlign.Start)
          .zIndex(10)
          .backgroundColor($r('app.color.place_panel_fill'))
          .borderRadius({ topLeft: Radius.l, topRight: Radius.l })
          .shadow({ radius: 12, color: AppColors.scrim })
          .onAreaChange((o: Area, n: Area) => {
            const h: number = Number(n.height);
            if (h > 0 && Math.abs(h - this.panelHeight) > 1) {
              this.panelHeight = h;
              this.map.setInsets({ top: 0, bottom: h, left: 0, right: 0 });
            }
          })
        }
        .width('100%')
        .height('100%')
        .visibility(this.covered ? Visibility.None : Visibility.Visible)
        .hitTestBehavior(HitTestMode.Transparent)

      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)
      .id('results_root')
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
    .backgroundColor(Color.Transparent)
    .hitTestBehavior(HitTestMode.Transparent)
    .onReady((ctx: NavDestinationContext) => {
      this.destId = ctx.navDestinationId ?? '';
      this.load(true);
    })
    .onHidden(() => { this.covered = true; })
    .onShown(() => {
      const wasCovered = this.covered;
      this.covered = false;
      if (wasCovered) {
        this.redraw();
      }
    })
    .onBackPressed(() => {
      this.clearMap();
      return false;
    })
    .id('page_Results')
  }
}
