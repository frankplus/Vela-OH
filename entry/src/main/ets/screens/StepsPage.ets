// Screen "Steps": a dialog-mode panel over the map listing the selected route's worded steps.
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { IconButton, Icons } from '../kit/Kit';
import { DirectionsStore } from '../model/DirectionsStore';
import { SettingsStore } from '../model/SettingsStore';
import { RouteStep } from '../model/RouteStep';
import { VelaMap } from '../map/VelaMap';
import { NavController } from '../model/nav/NavController';
import type { GeoPoint } from '../map/MapTypes';
import { window } from '@kit.ArkUI';
import { hilog } from '@kit.PerformanceAnalysisKit';
import type { common } from '@kit.AbilityKit';

@ComponentV2
export struct StepsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local steps: RouteStep[] = [];
  @Local summary: string = '';
  @Local panelHeight: number = 0;
  @Local safeBottom: number = 0;
  private fromNav: boolean = false;
  private fitKey: string = '';

  // The turn glyph, as Vela's maneuverGlyph: an origin dot, a flag at the end, an arrow for a turn.
  private symbolFor(step: RouteStep): Resource {
    const t = step.maneuverType.toLowerCase();
    const m = step.modifier.toLowerCase();
    if (step.index === 0 || t === 'depart' || t.indexOf('start') >= 0) {
      return Icons.forward;
    }
    if (t === 'arrive' || t.indexOf('destination') >= 0) {
      return Icons.flagFilled;
    }
    if (t.indexOf('roundabout') >= 0 || t.indexOf('rotary') >= 0) {
      return Icons.refresh;
    }
    if (m === 'uturn' || t.indexOf('uturn') >= 0) {
      return Icons.undo;
    }
    if (m.indexOf('left') >= 0) {
      return Icons.back;
    }
    return Icons.forward;
  }

  // The arrow's rotation in degrees (clockwise): back points left, forward points right;
  // straight points up, a slight turn leans up, a sharp one leans down.
  private angleFor(step: RouteStep): number {
    const t = step.maneuverType.toLowerCase();
    const m = step.modifier.toLowerCase();
    if (step.index === 0 || t === 'depart' || t.indexOf('start') >= 0) {
      return -90;
    }
    if (t === 'arrive' || t.indexOf('destination') >= 0 ||
      t.indexOf('roundabout') >= 0 || t.indexOf('rotary') >= 0 || m === 'uturn' || t.indexOf('uturn') >= 0) {
      return 0;
    }
    if (m === 'slight left') {
      return 45;
    }
    if (m === 'slight right') {
      return -45;
    }
    if (m === 'sharp left') {
      return -45;
    }
    if (m === 'sharp right') {
      return 45;
    }
    if (m === 'left' || m === 'right') {
      return 0;
    }
    // straight, continue, merge, a ramp or fork without a side: the forward arrow turned to point up
    return -90;
  }

  aboutToAppear(): void {
    this.reload();
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      window.getLastWindow(ctx).then((w: window.Window) => {
        const px: number = w.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR).bottomRect.height;
        this.safeBottom = this.getUIContext().px2vp(px);
      }).catch((e: Error) => {
        hilog.error(0x0000, 'VelaSteps', 'avoid area failed: %{public}s', e.message);
      });
    } catch (e) {
      hilog.error(0x0000, 'VelaSteps', 'window unavailable: %{public}s', (e as Error).message);
    }
  }

  private reload(): void {
    const store = DirectionsStore.getInstance();
    const settings = SettingsStore.getInstance();
    const nav = NavController.getInstance();
    if (nav.state.active) {
      this.fromNav = true;
      this.steps = nav.remainingSteps().slice();
      this.summary = `${this.durText(nav.state.remainingS)} · ${settings.formatDistance(nav.state.remainingM)}`;
      return;
    }
    this.fromNav = false;
    this.steps = store.steps().slice();
    const route = store.selected();
    if (route !== null) {
      this.summary = `${this.durText(route.durationS)} · ${settings.formatDistance(route.distanceM)}`;
    } else {
      this.summary = '';
    }
  }

  private durText(seconds: number): string {
    const settings = SettingsStore.getInstance();
    if (seconds < 3600) {
      return settings.formatDuration(seconds);
    }
    const total: number = Math.round(seconds / 60);
    const h: number = Math.floor(total / 60);
    const m: number = total % 60;
    try {
      const ctx: common.UIAbilityContext = this.getUIContext().getHostContext() as common.UIAbilityContext;
      return ctx.resourceManager.getStringByNameSync('directions_hours_minutes', h, m);
    } catch (e) {
      return settings.formatDuration(seconds);
    }
  }

  // From Directions the route is fitted above the panel; from Navigation the camera is Navigation's.
  private applyInsets(): void {
    if (this.fromNav || this.panelHeight <= 0) {
      return;
    }
    const map: VelaMap = VelaMap.shared();
    map.setInsets({ top: 0, bottom: this.panelHeight, left: 0, right: 0 });
    const route = DirectionsStore.getInstance().selected();
    if (route !== null && route.lats.length >= 2 && this.fitKey !== `${route.id}|${Math.round(this.panelHeight)}`) {
      this.fitKey = `${route.id}|${Math.round(this.panelHeight)}`;
      const pts: GeoPoint[] = [];
      for (let k = 0; k < route.lats.length; k++) {
        pts.push({ lat: route.lats[k], lng: route.lngs[k] });
      }
      map.fitPoints(pts, 17);
    }
  }

  // Directions applies its own insets again when it is shown.
  private close(): void {
    this.pathStack.pop();
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          Blank().layoutWeight(4)
          Column() {
            Row() {
              Text($r('app.string.title_Steps'))
                .fontSize(Type.subtitle)
                .fontColor(AppColors.textPrimary)
                .fontWeight(FontWeight.Medium)
                .layoutWeight(1)
              IconButton({
                symbol: Icons.close,
                label: $r('app.string.steps_close_label'),
                eid: 'steps_close',
                onTap: () => { this.close(); }
              })
            }
            .width('100%')
            .height(Size.appBar)
            .padding({ left: Space.l, right: Space.s })

            Text(this.summary)
              .id('steps_summary')
              .margin({ bottom: Space.s })
              .width('100%')
              .constraintSize({ minHeight: 24 })
              .padding({ left: Space.l, right: Space.l })
              .fontSize(Type.body)
              .fontColor(AppColors.brand)

            List() {
              Repeat<RouteStep>(this.steps)
                .each((ri: RepeatItem<RouteStep>) => {
                  ListItem() {
                    Row({ space: Space.m }) {
                      Stack() {
                        SymbolGlyph(this.symbolFor(ri.item))
                          .fontSize(Size.icon)
                          .fontColor([AppColors.brand])
                          .rotate({ angle: this.angleFor(ri.item) })
                      }
                      .width(Size.tap)
                      .height(Size.tap)
                      .flexShrink(0)
                      .borderRadius(Radius.pill)
                      .backgroundColor(AppColors.brandSoft)
                      Text(ri.item.instruction)
                        .id(`step_text_${ri.index}`)
                        .layoutWeight(1)
                        .fontSize(Type.body)
                        .fontColor(AppColors.textPrimary)
                        .constraintSize({ minHeight: 24 })
                      Text(SettingsStore.getInstance().formatDistance(ri.item.distanceM))
                        .id(`step_distance_${ri.index}`)
                        .fontSize(Type.secondary)
                        .fontColor(AppColors.textSecondary)
                        .constraintSize({ minHeight: 24 })
                    }
                    .id(`step_row_${ri.index}`)
                    .width('100%')
                    .constraintSize({ minHeight: Size.row })
                    .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.s })
                    .alignItems(VerticalAlign.Center)
                    .backgroundColor($r('app.color.steps_panel'))
                    .onClick(() => {
                      if (!this.fromNav) {
                        VelaMap.shared().flyTo({ lat: ri.item.lat, lng: ri.item.lng }, 17);
                      }
                    })
                  }
                })
                .key((item: RouteStep) => `${item.index}_${item.instruction}_${item.distanceM}`)
                .virtualScroll()
            }
            .id('steps_list')
            .layoutWeight(1)
            .width('100%')
            .padding({ bottom: this.safeBottom + Space.xl })
            .clip(true)
            .divider({ strokeWidth: 1, color: AppColors.divider, startMargin: Space.l + Size.tap + Space.m })
          }
          .layoutWeight(6)
          .width('100%')
          .padding({ bottom: Space.xl })
          .backgroundColor($r('app.color.steps_panel'))
          .shadow({ radius: Space.l, color: AppColors.scrim, offsetY: -2 })
          .borderRadius({ topLeft: Radius.l, topRight: Radius.l })
          .onAreaChange((oldArea: Area, newArea: Area) => {
            this.panelHeight = Number(newArea.height);
            this.applyInsets();
          })
        }
        .width('100%')
        .height('100%')
        .hitTestBehavior(HitTestMode.Transparent)
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .mode(NavDestinationMode.DIALOG)
    .hideTitleBar(true)
    .backgroundColor(Color.Transparent)
    .hitTestBehavior(HitTestMode.Transparent)
    .id('page_Steps')
    .onShown(() => { this.reload(); })
  }
}
