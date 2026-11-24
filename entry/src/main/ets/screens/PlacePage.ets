// Screen "Place": a panel over the map with the place's name, actions and details.
import { hilog } from '@kit.PerformanceAnalysisKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { uiObserver } from '@kit.ArkUI';
import type { common } from '@kit.AbilityKit';
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { IconButton, Icons, PrimaryButton, SecondaryButton } from '../kit/Kit';
import { PlaceInfoRow } from '../components/place/PlaceInfoRow';
import { Place } from '../model/Place';
import { SearchStore } from '../model/SearchStore';
import { SavedStore } from '../model/SavedStore';
import { HistoryStore } from '../model/HistoryStore';
import { SettingsStore } from '../model/SettingsStore';
import { DirectionsStore } from '../model/DirectionsStore';
import { VelaMap, MapPin, PinKind } from '../map/VelaMap';

@ComponentV2
export struct PlacePage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local routeParam: string = '';
  @Local place: Place | null = null;
  @Local saved: boolean = false;
  @Local panelHeight: number = 0;
  @Local covered: boolean = false;
  private described: boolean = false;
  private destId: string = '';
  private switchListener: (info: uiObserver.NavDestinationSwitchInfo) => void =
    (info: uiObserver.NavDestinationSwitchInfo) => { this.onSwitch(info); };

  aboutToAppear(): void {
    this.getUIContext().getUIObserver().on('navDestinationSwitch', this.switchListener);
  }

  aboutToDisappear(): void {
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

  // Place is a dialog-mode destination: when another one (Directions, Steps) is pushed above it,
  // it gets no onHidden, so the panel is hidden whenever Place is not the top of the stack.
  private onSwitch(info: uiObserver.NavDestinationSwitchInfo): void {
    const to: Object = info.to as Object;
    let top = false;
    if (typeof to !== 'string') {
      const dest = to as uiObserver.NavDestinationInfo;
      const mine = this.myDestId();
      top = mine.length > 0 ? dest.navDestinationId === mine : dest.name.toString() === 'Place';
    }
    const wasCovered = this.covered;
    this.covered = !top;
    if (top && wasCovered && this.routeParam.length > 0) {
      this.load();
    }
  }

  private describeWithRetry(id: string, attempt: number): void {
    SearchStore.getInstance().describe(id).then((q: Place | null) => {
      if (q !== null && q.address.length > 0) {
        this.place = q;
        this.applyMap(q);
        HistoryStore.getInstance().addPlace(q).catch((e: Error) => {
          hilog.error(0x0001, 'Place', 'history failed: %{public}s', e.message);
          this.toast($r('app.string.place_action_failed'));
        });
      } else if (attempt < 4) {
        setTimeout(() => { this.describeWithRetry(id, attempt + 1); }, 1500);
      }
    }).catch((e: Error) => {
      hilog.error(0x0001, 'Place', 'describe failed: %{public}s', e.message);
      if (attempt < 4) {
        setTimeout(() => { this.describeWithRetry(id, attempt + 1); }, 1500);
      }
    });
  }

  private load(): void {
    const p: Place | null = SearchStore.getInstance().place(this.routeParam);
    this.place = p;
    if (p === null) {
      return;
    }
    this.saved = SavedStore.getInstance().isSaved(p);
    this.applyMap(p);
    HistoryStore.getInstance().addPlace(p).catch((e: Error) => {
      hilog.error(0x0001, 'Place', 'history failed: %{public}s', e.message);
      this.toast($r('app.string.place_action_failed'));
    });
    if (p.address.length === 0 && !this.described) {
      this.described = true;
      this.describeWithRetry(p.id, 1);
    }
  }

  private applyMap(p: Place): void {
    const kind: PinKind = p.source === 'dropped' ? 'dropped' : 'place';
    const pin: MapPin = { id: p.id, lat: p.lat, lng: p.lng, title: p.name, kind: kind, selected: true };
    const map = VelaMap.shared();
    map.setPins([pin]);
    map.setInsets({ top: 0, bottom: this.panelHeight, left: 0, right: 0 });
    map.flyTo({ lat: p.lat, lng: p.lng }, 16);
  }

  private clearMap(): void {
    const map = VelaMap.shared();
    map.setPins([]);
    map.setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
  }

  private closePanel(): void {
    this.clearMap();
    this.pathStack.pop();
  }

  private toast(message: ResourceStr): void {
    this.getUIContext().getPromptAction().showToast({ message: message });
  }

  private async copyText(text: string): Promise<void> {
    const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
    await pasteboard.getSystemPasteboard().setData(data);
  }

  private async copyAddress(p: Place): Promise<void> {
    try {
      await this.copyText(p.address);
      this.toast($r('app.string.place_address_copied'));
    } catch (e) {
      hilog.error(0x0001, 'Place', 'copy failed: %{public}s', JSON.stringify(e));
      this.toast($r('app.string.place_action_failed'));
    }
  }

  private async share(p: Place): Promise<void> {
    const text = SearchStore.getInstance().shareText(p);
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await ctx.startAbility({
        action: 'ohos.want.action.sendData',
        type: 'text/plain',
        parameters: { 'ohos.extra.text': text, 'sharedText': text }
      });
    } catch (e) {
      hilog.warn(0x0001, 'Place', 'share unavailable: %{public}s', JSON.stringify(e));
      try {
        await this.copyText(text);
        this.toast($r('app.string.place_link_copied'));
      } catch (e2) {
        hilog.error(0x0001, 'Place', 'copy failed: %{public}s', JSON.stringify(e2));
        this.toast($r('app.string.place_action_failed'));
      }
    }
  }

  private async openUri(action: string, uri: string): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await ctx.startAbility({ action: action, uri: uri });
    } catch (e) {
      hilog.error(0x0001, 'Place', 'open failed: %{public}s', JSON.stringify(e));
      this.toast($r('app.string.place_action_failed'));
    }
  }

  private async toggleSave(p: Place): Promise<void> {
    try {
      this.saved = await SavedStore.getInstance().toggleSave(p);
    } catch (e) {
      hilog.error(0x0001, 'Place', 'save failed: %{public}s', JSON.stringify(e));
      this.toast($r('app.string.place_action_failed'));
    }
  }

  private async setHomeWork(p: Place, home: boolean): Promise<void> {
    try {
      if (home) {
        await SavedStore.getInstance().setHome(p);
        this.toast($r('app.string.place_set_home'));
      } else {
        await SavedStore.getInstance().setWork(p);
        this.toast($r('app.string.place_set_work'));
      }
    } catch (e) {
      hilog.error(0x0001, 'Place', 'set failed: %{public}s', JSON.stringify(e));
      this.toast($r('app.string.place_action_failed'));
    }
  }

  private categoryLine(): ResourceStr {
    const p = this.place;
    if (p === null) {
      return '';
    }
    const d = SearchStore.getInstance().distanceMeters(p);
    const dist = d >= 0 ? SettingsStore.getInstance().formatDistance(d) : '';
    if (p.category.length > 0 && dist.length > 0) {
      return $r('app.string.place_category_distance', p.category, dist);
    }
    return p.category.length > 0 ? p.category : dist;
  }

  private hasCategoryLine(): boolean {
    const p = this.place;
    if (p === null) {
      return false;
    }
    return p.category.length > 0 || SearchStore.getInstance().distanceMeters(p) >= 0;
  }

  private coordinates(): string {
    const p = this.place;
    return p === null ? '—' : `${p.lat.toFixed(6)}, ${p.lng.toFixed(6)}`;
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Scroll() {
          Column() {
            Row({ space: Space.s }) {
              Text(this.place !== null && this.place.name.length > 0 ? this.place.name : $r('app.string.place_dropped_pin'))
                .id('place_name')
                .layoutWeight(1)
                .fontSize(Type.title)
                .fontWeight(FontWeight.Bold)
                .maxLines(2)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .fontColor(AppColors.textPrimary)
                .constraintSize({ minHeight: 24 })
              Column() {
                IconButton({
                  symbol: this.saved ? Icons.bookmarkFilled : Icons.bookmark,
                  label: this.saved ? $r('app.string.place_saved') : $r('app.string.place_save'),
                  eid: 'place_save',
                  tint: this.saved ? AppColors.brand : AppColors.icon,
                  onTap: () => {
                    if (this.place !== null) {
                      this.toggleSave(this.place);
                    }
                  }
                })
                Text(this.saved ? $r('app.string.place_saved') : $r('app.string.place_save'))
                  .id('place_save_label')
                  .fontSize(Type.caption)
                  .fontColor(AppColors.textSecondary)
                  .constraintSize({ minHeight: 16 })
              }
              IconButton({
                symbol: Icons.share,
                label: $r('app.string.place_share'),
                eid: 'place_share',
                onTap: () => {
                  if (this.place !== null) {
                    this.share(this.place);
                  }
                }
              })
              IconButton({
                symbol: Icons.close,
                label: $r('app.string.place_close'),
                eid: 'place_close',
                onTap: () => { this.closePanel(); }
              })
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)

            if (this.hasCategoryLine()) {
              Text(this.categoryLine())
                .id('place_category')
                .width('100%')
                .fontSize(Type.secondary)
                .fontColor(AppColors.textSecondary)
                .constraintSize({ minHeight: 24 })
            }

            Row({ space: Space.s }) {
              PrimaryButton({
                label: $r('app.string.place_directions'),
                eid: 'place_directions',
                fill: false,
                onTap: () => {
                  if (this.place !== null) {
                    DirectionsStore.getInstance().setTo(this.place.id);
                  }
                  this.covered = true;
                  this.pathStack.pushPathByName('Directions', '');
                }
              })
              if (this.place !== null && this.place.phone.length > 0) {
                SecondaryButton({
                  label: $r('app.string.place_call'),
                  eid: 'place_call',
                  fill: false,
                  onTap: () => {
                    if (this.place !== null) {
                      this.openUri('ohos.want.action.dial', `tel:${this.place.phone}`);
                    }
                  }
                })
              }
              if (this.place !== null && this.place.website.length > 0) {
                SecondaryButton({
                  label: $r('app.string.place_website'),
                  eid: 'place_website',
                  fill: false,
                  onTap: () => {
                    if (this.place !== null) {
                      this.openUri('ohos.want.action.viewData', this.place.website);
                    }
                  }
                })
              }
            }
            .width('100%')
            .margin({ top: Space.m, bottom: Space.s })

            if (this.place !== null && this.place.address.length > 0) {
              PlaceInfoRow({
                symbol: Icons.location,
                text: this.place.address,
                eid: 'place_address',
                rowId: 'place_address_row',
                onTap: () => {
                  if (this.place !== null) {
                    this.copyAddress(this.place);
                  }
                }
              })
            }
            PlaceInfoRow({ symbol: Icons.map, text: this.coordinates(), eid: 'place_coordinates' })
            if (this.place !== null && this.place.phone.length > 0) {
              PlaceInfoRow({ symbol: Icons.phone, text: this.place.phone, eid: 'place_phone' })
            }
            if (this.place !== null && this.place.website.length > 0) {
              PlaceInfoRow({ symbol: Icons.link, text: this.place.website, eid: 'place_website_row' })
            }
            if (this.place !== null && this.place.hours.length > 0) {
              PlaceInfoRow({ symbol: Icons.clock, text: this.place.hours, eid: 'place_hours' })
            }
            PlaceInfoRow({
              symbol: Icons.home,
              text: $r('app.string.place_set_home'),
              eid: 'place_set_home',
              brand: true,
              onTap: () => {
                if (this.place !== null) {
                  this.setHomeWork(this.place, true);
                }
              }
            })
            PlaceInfoRow({
              symbol: Icons.folder,
              text: $r('app.string.place_set_work'),
              eid: 'place_set_work',
              brand: true,
              onTap: () => {
                if (this.place !== null) {
                  this.setHomeWork(this.place, false);
                }
              }
            })
          }
          .width('100%')
          .padding({ top: Space.l, bottom: Space.l, left: Space.l, right: Space.l })
          .alignItems(HorizontalAlign.Start)
        }
        .align(Alignment.Top)
        .width('100%')
        .constraintSize({ maxHeight: '85%' })
        .backgroundColor($r('app.color.place_panel_fill'))
        .visibility(this.covered ? Visibility.Hidden : Visibility.Visible)
        .borderRadius({ topLeft: Radius.l, topRight: Radius.l })
        .onAreaChange((oldValue: Area, newValue: Area) => {
          const h = Number(newValue.height);
          if (Math.abs(h - this.panelHeight) > 1) {
            this.panelHeight = h;
            if (this.place !== null) {
              this.applyMap(this.place);
            }
          }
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
    .id('page_Place')
    .onReady((ctx: NavDestinationContext) => {
      this.routeParam = ctx.pathInfo.param as string;
      this.destId = ctx.navDestinationId ?? '';
      this.load();
    })
    .onHidden(() => {
      this.covered = true;
    })
    .onShown(() => {
      this.covered = false;
      if (this.routeParam.length > 0) {
        this.load();
      }
    })
    .onBackPressed(() => {
      this.clearMap();
      return false;
    })
  }
}
