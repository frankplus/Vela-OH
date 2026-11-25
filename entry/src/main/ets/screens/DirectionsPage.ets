// Screen "Directions": a dialog-mode destination over the map: the From/To card at the top, the route panel at the
// bottom, the map visible between them. The trip lives in DirectionsStore.
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { ContentDialog, IconButton, Icons, SecondaryButton, TextButton, ToggleRow } from '../kit/Kit';
import { FromToCard } from '../components/directions/FromToCard';
import { DirectionsStore } from '../model/DirectionsStore';
import { SearchStore } from '../model/SearchStore';
import { SettingsStore } from '../model/SettingsStore';
import { Route } from '../model/Route';
import { Place } from '../model/Place';
import { GeoPoint, MapPin, RouteLine, VelaMap } from '../map/VelaMap';
import { NavController } from '../model/nav/NavController';
import { buildShareWant } from '../components/directions/ShareWant';
import type { common } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const MODES: string[] = ['drive', 'walk', 'bike'];

@ComponentV2
export struct DirectionsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local routeParam: string = '';
  @Local mode: string = 'drive';
  @Local routes: Route[] = [];
  @Local selIdx: number = 0;
  @Local loading: boolean = false;
  @Local failed: boolean = false;
  @Local noStart: boolean = true;
  @Local fromText: ResourceStr = $r('app.string.directions_choose_start');
  @Local toText: ResourceStr = '';
  @Local times: string[] = ['', '', ''];
  @Local optionsShown: boolean = false;
  @Local topH: number = 0;
  @Local bottomH: number = 0;
  private token: number = 0;
  private fitKey: string = '';
  private settings: SettingsStore = SettingsStore.getInstance();
  private dirs: DirectionsStore = DirectionsStore.getInstance();

  private modeLabel(): Resource {
    if (this.mode === 'walk') {
      return $r('app.string.directions_walk');
    }
    return this.mode === 'bike' ? $r('app.string.directions_bike') : $r('app.string.directions_drive');
  }

  private tabDescription(m: string, idx: number): Resource {
    const t: string = this.times[idx];
    if (t.length === 0) {
      return m === 'walk' ? $r('app.string.directions_walk') :
        (m === 'bike' ? $r('app.string.directions_bike') : $r('app.string.directions_drive'));
    }
    if (m === 'walk') {
      return $r('app.string.directions_tab_walk_a11y', t);
    }
    return m === 'bike' ? $r('app.string.directions_tab_bike_a11y', t) : $r('app.string.directions_tab_drive_a11y', t);
  }

  private placeText(p: Place): ResourceStr {
    if (p.id === 'my_location') {
      return $r('app.string.directions_your_location');
    }
    return p.name.length > 0 ? p.name : p.address;
  }

  private reload(): void {
    const from: Place | null = this.dirs.from();
    const to: Place | null = this.dirs.to();
    this.mode = this.dirs.mode();
    this.toText = to !== null ? this.placeText(to) : '';
    if (from === null) {
      this.noStart = true;
      this.fromText = $r('app.string.directions_choose_start');
      this.routes = [];
      this.drawMap();
      return;
    }
    this.noStart = false;
    this.fromText = this.placeText(from);
    if (to === null) {
      return;
    }
    if (this.dirs.cached(this.mode).length > 0) {
      this.sync();
    } else {
      this.load();
    }
  }

  private async load(): Promise<void> {
    const mine: number = ++this.token;
    this.failed = false;
    this.loading = true;
    this.routes = [];
    try {
      await this.dirs.fetch(this.mode);
      if (mine === this.token) {
        this.sync();
      }
    } catch (e) {
      hilog.error(0x0001, 'VelaRoute', 'route request failed: %{public}s', (e as Error).message);
      if (mine === this.token) {
        this.failed = true;
        this.drawMap();
      }
    }
    if (mine === this.token) {
      this.loading = false;
    }
  }

  private sync(): void {
    this.routes = this.dirs.cached(this.mode).slice();
    this.selIdx = this.dirs.selectedIndex();
    const next: string[] = [];
    for (const m of MODES) {
      const d: number = this.dirs.modeDuration(m);
      next.push(d >= 0 ? this.durText(d) : '');
    }
    this.times = next;
    this.drawMap();
  }

  private drawMap(): void {
    const map: VelaMap = VelaMap.shared();
    const from: Place | null = this.dirs.from();
    const to: Place | null = this.dirs.to();
    const pins: MapPin[] = [];
    if (from !== null) {
      pins.push({ id: 'dir_start', lat: from.lat, lng: from.lng, title: '', kind: 'start', selected: false });
    }
    if (to !== null) {
      pins.push({ id: 'dir_stop', lat: to.lat, lng: to.lng, title: '', kind: 'stop', selected: true });
    }
    map.setPins(pins);
    const lines: RouteLine[] = [];
    let fit: GeoPoint[] = [];
    for (let i = 0; i < this.routes.length; i++) {
      const r: Route = this.routes[i];
      const pts: GeoPoint[] = [];
      for (let k = 0; k < r.lats.length; k++) {
        pts.push({ lat: r.lats[k], lng: r.lngs[k] });
      }
      if (pts.length >= 2) {
        lines.push({ id: `route_${i}`, points: pts, selected: i === this.selIdx });
        if (i === this.selIdx) {
          fit = pts;
        }
      }
    }
    map.setRoutes(lines);
    if (fit.length === 0 && pins.length > 0) {
      for (const p of pins) {
        fit.push({ lat: p.lat, lng: p.lng });
      }
    }
    const key: string = `${pins.length}|${this.mode}|${this.routes.length}|${this.selIdx}|${fit.length}|` +
      `${Math.round(this.topH)}|${Math.round(this.bottomH)}`;
    if (fit.length > 0 && this.topH > 0 && this.bottomH > 0 && key !== this.fitKey) {
      this.fitKey = key;
      map.setInsets({ top: this.topH, bottom: this.bottomH, left: 0, right: 0 });
      map.fitPoints(fit, 17);
    }
  }

  // Both heights known: the insets follow them and the camera fits the route again.
  private applyInsets(): void {
    VelaMap.shared().setInsets({ top: this.topH, bottom: this.bottomH, left: 0, right: 0 });
    if (this.topH > 0 && this.bottomH > 0 && (this.routes.length > 0 || this.dirs.to() !== null)) {
      this.drawMap();
    }
  }

  private async startNav(): Promise<void> {
    const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const result: string = await NavController.getInstance().start(ctx);
    if (result === 'denied') {
      this.getUIContext().showAlertDialog({
        message: $r('app.string.directions_location_off'),
        autoCancel: true,
        confirm: { value: $r('app.string.directions_alert_ok'), action: () => {} }
      });
      return;
    }
    if (result === 'no_route') {
      return;
    }
    if (result === 'started_from_here') {
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.directions_started_from_here') });
    }
    this.token++;
    VelaMap.shared().setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
    this.pathStack.clear(false);
    this.pathStack.pushPathByName('Navigation', '');
  }

  // A dialog destination leaves the page under it drawn: Place's panel would sit behind this one. Place leaves the
  // stack while Directions is open and comes back, for the same destination, when Directions closes.
  private hidePlace(): void {
    const names: string[] = this.pathStack.getAllPathName();
    if (names.indexOf('Place') >= 0) {
      this.pathStack.removeByName('Place');
    }
  }

  private closeAll(): void {
    const map: VelaMap = VelaMap.shared();
    const to: Place | null = this.dirs.to();
    this.token++;
    map.setRoutes([]);
    map.setPins([]);
    map.setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
    this.dirs.clear();
    if (to !== null && SearchStore.getInstance().place(to.id) !== null) {
      this.pathStack.replacePathByName('Place', to.id);
    } else {
      this.pathStack.pop();
    }
  }

  // The duration as the screen shows it: whole hours keep their minutes ("2 h 0 min"), so every time reads alike.
  private durText(seconds: number): string {
    if (seconds < 3600) {
      return this.settings.formatDuration(seconds);
    }
    const total: number = Math.round(seconds / 60);
    const h: number = Math.floor(total / 60);
    const m: number = total % 60;
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      return ctx.resourceManager.getStringByNameSync('directions_hours_minutes', h, m);
    } catch (e) {
      hilog.error(0x0001, 'VelaRoute', 'duration format failed: %{public}s', (e as Error).message);
      return this.settings.formatDuration(seconds);
    }
  }

  private pick(target: string): void {
    SearchStore.getInstance().setPickTarget(target);
    this.fitKey = '';
    this.pathStack.pushPathByName('Search', '');
  }

  private chooseMode(m: string): void {
    if (m === this.mode) {
      return;
    }
    this.dirs.setMode(m);
    this.mode = m;
    this.fitKey = '';
    if (this.dirs.cached(m).length > 0) {
      this.sync();
    } else {
      this.load();
    }
  }

  private swap(): void {
    this.dirs.swap();
    this.fitKey = '';
    this.reload();
  }

  private async share(): Promise<void> {
    const to: Place | null = this.dirs.to();
    if (to === null) {
      return;
    }
    let text: string = SearchStore.getInstance().shareText(to);
    if (this.routes.length > 0) {
      const r: Route = this.routes[this.selIdx];
      text = `${text}\n${this.routeTime(r)} (${this.settings.formatDistance(r.distanceM)}) ${r.via}`;
    }
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await ctx.startAbility(buildShareWant(text));
    } catch (e) {
      try {
        const data: pasteboard.PasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
        await pasteboard.getSystemPasteboard().setData(data);
        this.getUIContext().getPromptAction().showToast({ message: $r('app.string.directions_link_copied') });
      } catch (err) {
        hilog.error(0x0001, 'VelaRoute', 'share failed: %{public}s', (err as Error).message);
      }
    }
  }

  private routeTime(r: Route): string {
    return this.durText(r.durationS);
  }

  @Builder
  modeTab(id: string, timeId: string, idx: number, m: string) {
    Column() {
      Row({ space: Space.xs }) {
        SymbolGlyph(m === 'drive' ? Icons.car : (m === 'walk' ? Icons.person : $r('sys.symbol.bicycle')))
          .fontSize(Size.icon)
          .fontColor([this.mode === m ? AppColors.brand : AppColors.iconSecondary])
        Text(this.times[idx].length > 0 ? this.times[idx] : $r('app.string.directions_dash'))
          .id(timeId)
          .fontSize(Type.secondary)
          .fontColor(this.mode === m ? AppColors.brand :
            (this.times[idx].length > 0 ? AppColors.textSecondary : AppColors.textTertiary))
          .constraintSize({ minWidth: Size.icon, minHeight: Space.l })
          .textAlign(TextAlign.Center)
      }
      .height(Size.button)
      .justifyContent(FlexAlign.Center)
      Column().width('100%').height(3).backgroundColor(this.mode === m ? AppColors.brand : Color.Transparent)
    }
    .id(id)
    .layoutWeight(1)
    .opacity(this.times[idx].length > 0 ? 1 : 0.4)
    .accessibilityGroup(true)
    .accessibilityText(this.tabDescription(m, idx))
    .accessibilityDescription(this.tabDescription(m, idx))
    .onClick(() => { this.chooseMode(m); })
  }

  @Builder
  panelHeader() {
    Row({ space: Space.s }) {
      Text(this.modeLabel())
        .layoutWeight(1)
        .fontSize(Type.subtitle)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.textPrimary)
      if (this.mode === 'drive') {
        IconButton({ symbol: Icons.tune, label: $r('app.string.directions_options_label'), eid: 'directions_options',
          onTap: () => { this.optionsShown = true; } })
      }
      IconButton({ symbol: Icons.share, label: $r('app.string.directions_share_label'), eid: 'directions_share',
        onTap: () => { this.share(); } })
      IconButton({ symbol: Icons.close, label: $r('app.string.directions_close_label'), eid: 'directions_close',
        onTap: () => { this.closeAll(); } })
    }
    .width('100%')
  }

  @Builder
  routeBody() {
    if (this.noStart) {
      Row() {
        Text($r('app.string.directions_choose_start_panel'))
          .id('directions_no_start')
          .layoutWeight(1)
          .constraintSize({ minHeight: 24 })
          .fontSize(Type.subtitle)
          .fontColor(AppColors.textPrimary)
        SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(Size.icon).fontColor([AppColors.brand])
      }
      .width('100%')
      .height(Size.row)
      .padding({ left: Space.m, right: Space.m })
      .backgroundColor(AppColors.brandSoft)
      .borderRadius(Radius.m)
      .onClick(() => { this.pick('from'); })
    } else if (this.loading) {
      Text($r('app.string.directions_loading'))
        .id('directions_loading')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.body)
        .fontColor(AppColors.textSecondary)
    } else if (this.failed) {
      Text($r('app.string.directions_error'))
        .id('directions_error')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.body)
        .fontColor(AppColors.danger)
      TextButton({ label: $r('app.string.directions_retry'), eid: 'directions_retry', onTap: () => { this.load(); } })
    } else if (this.routes.length > 0) {
      Text($r('app.string.directions_summary', this.routeTime(this.routes[this.selIdx]),
        this.settings.formatDistance(this.routes[this.selIdx].distanceM)))
        .id('route_summary')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.display)
        .fontColor(AppColors.brand)
      Text($r('app.string.directions_via', this.routes[this.selIdx].via))
        .id('route_via')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
      Scroll() {
        Column() {
          ForEach(this.routes, (r: Route, i: number) => {
            Row({ space: Space.m }) {
              Text(this.routeTime(r)).fontSize(Type.body)
                .fontColor(i === this.selIdx ? AppColors.brand : AppColors.textPrimary)
              Text(this.settings.formatDistance(r.distanceM)).fontSize(Type.secondary)
                .fontColor(AppColors.textSecondary)
              Text($r('app.string.directions_via', r.via)).layoutWeight(1).fontSize(Type.secondary)
                .fontColor(AppColors.textSecondary).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
            .id(`route_row_${i}`)
            .width('100%')
            .height(Size.row)
            .backgroundColor(i === this.selIdx ? AppColors.brandSoft : Color.Transparent)
            .borderRadius(Radius.s)
            .padding({ left: Space.s, right: Space.s })
            .onClick(() => {
              this.dirs.select(i);
              this.selIdx = this.dirs.selectedIndex();
              this.drawMap();
            })
          }, (r: Route, i: number) => `${i}_${r.id}_${i === this.selIdx}`)
        }
      }
      .align(Alignment.Top)
      .constraintSize({ maxHeight: Size.row * 3 })
      Row({ space: Space.s }) {
        Button({ type: ButtonType.Capsule }) {
          Row({ space: Space.xs }) {
            SymbolGlyph($r('sys.symbol.navigation')).fontSize(Size.icon).fontColor([AppColors.onBrand])
            Text($r('app.string.directions_start_nav')).fontSize(Type.body).fontWeight(FontWeight.Medium)
              .fontColor(AppColors.onBrand)
          }
        }
        .id('start_nav')
        .height(Size.button)
        .backgroundColor(AppColors.brand)
        .layoutWeight(1)
        .onClick(() => { this.startNav(); })
        SecondaryButton({ label: $r('app.string.directions_steps'), eid: 'directions_steps',
          onTap: () => { this.pathStack.pushPathByName('Steps', ''); } })
          .layoutWeight(1)
        SecondaryButton({ label: $r('app.string.directions_share_label'), eid: 'directions_share_pill',
          onTap: () => { this.share(); } })
          .layoutWeight(1)
      }
      .width('100%')
    }
  }

  @Builder
  routePanel() {
    Column({ space: Space.s }) {
      this.panelHeader()
      Row() {
        this.modeTab('mode_drive', 'mode_drive_time', 0, 'drive')
        this.modeTab('mode_walk', 'mode_walk_time', 1, 'walk')
        this.modeTab('mode_bike', 'mode_bike_time', 2, 'bike')
      }
      .width('100%')
      this.routeBody()
    }
    .width('100%')
    .padding({ top: Space.l, left: Space.l, right: Space.l, bottom: Space.xl })
    .backgroundColor($r('app.color.directions_fill'))
    .borderRadius({ topLeft: Radius.l, topRight: Radius.l })
    .onAreaChange((o: Area, n: Area) => {
      this.bottomH = Number(n.height);
      this.applyInsets();
    })
  }

  @Builder
  optionsContent() {
    Column() {
      ToggleRow({ title: $r('app.string.directions_avoid_tolls'), isOn: this.settings.get().avoidTolls,
        eid: 'avoid_tolls_switch',
        onChange: (on: boolean) => { this.settings.setAvoidTolls(on).catch(() => { this.optionFailed(); }); } })
      ToggleRow({ title: $r('app.string.directions_avoid_highways'), isOn: this.settings.get().avoidHighways,
        eid: 'avoid_highways_switch',
        onChange: (on: boolean) => { this.settings.setAvoidHighways(on).catch(() => { this.optionFailed(); }); } })
      ToggleRow({ title: $r('app.string.directions_avoid_ferries'), isOn: this.settings.get().avoidFerries,
        eid: 'avoid_ferries_switch',
        onChange: (on: boolean) => { this.settings.setAvoidFerries(on).catch(() => { this.optionFailed(); }); } })
    }
  }

  private optionFailed(): void {
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.directions_option_failed') });
  }

  private optionsClosed(): void {
    this.optionsShown = false;
    this.dirs.invalidate();
    this.fitKey = '';
    this.reload();
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column({ space: Space.s }) {
          FromToCard({
            fromText: this.fromText,
            toText: this.toText,
            noStart: this.noStart,
            onBack: () => { this.closeAll(); },
            onFrom: () => { this.pick('from'); },
            onTo: () => { this.pick('to'); },
            onSwap: () => { this.swap(); },
            onHeight: (h: number) => {
              this.topH = h;
              this.applyInsets();
            }
          })
          Column().layoutWeight(1).width('100%').hitTestBehavior(HitTestMode.Transparent)
          this.routePanel()
        }
        .width('100%')
        .height('100%')
        .padding({ top: Space.xl, left: Space.s, right: Space.s })
        .hitTestBehavior(HitTestMode.Transparent)

        ContentDialog({
          shown: this.optionsShown,
          title: $r('app.string.directions_options_label'),
          confirmLabel: $r('app.string.directions_done'),
          showCancel: false,
          onConfirm: () => { this.optionsClosed(); },
          onClose: () => {
            if (this.optionsShown) {
              this.optionsClosed();
            }
          },
          content: () => { this.optionsContent(); }
        })
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
    .hitTestBehavior(HitTestMode.Transparent)
    .backgroundColor(Color.Transparent)
    .id('page_Directions')
    .onReady((ctx: NavDestinationContext) => {
      this.routeParam = ctx.pathInfo.param as string;
    })
    .onShown(() => {
      this.hidePlace();
      this.fitKey = '';
      VelaMap.shared().setInsets({ top: this.topH, bottom: this.bottomH, left: 0, right: 0 });
      this.reload();
    })
    .onBackPressed(() => {
      this.closeAll();
      return true;
    })
  }
}
