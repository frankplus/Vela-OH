// Screen "Steps": a dialog-mode panel over the map listing the selected route's worded steps.
import { AppColors, Radius, Size, Space, Type } from '../theme/Theme';
import { IconButton, Icons } from '../kit/Kit';
import { DirectionsStore } from '../model/DirectionsStore';
import { SettingsStore } from '../model/SettingsStore';
import { RouteStep } from '../model/RouteStep';
import { VelaMap } from '../map/VelaMap';

@ComponentV2
export struct StepsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local steps: RouteStep[] = [];
  @Local summary: string = '';
  @Local panelHeight: number = 0;

  private symbolFor(step: RouteStep): Resource {
    const t = step.maneuverType;
    const m = step.modifier;
    if (t === 'arrive') {
      return Icons.location;
    }
    if (t === 'roundabout' || t === 'rotary' || t === 'roundabout turn') {
      return Icons.refresh;
    }
    if (t === 'on ramp' || t === 'off ramp' || t === 'fork' || t === 'ramp') {
      return Icons.chevronUp;
    }
    if (m === 'uturn') {
      return Icons.undo;
    }
    if (m === 'left' || m === 'sharp left' || m === 'slight left') {
      return Icons.chevronLeft;
    }
    if (m === 'right' || m === 'sharp right' || m === 'slight right') {
      return Icons.chevronRight;
    }
    return Icons.chevronUp;
  }

  private reload(): void {
    const store = DirectionsStore.getInstance();
    const settings = SettingsStore.getInstance();
    this.steps = store.steps().slice();
    const route = store.selected();
    if (route !== null) {
      this.summary = `${settings.formatDuration(route.durationS)} · ${settings.formatDistance(route.distanceM)}`;
    } else {
      this.summary = '';
    }
  }

  private applyInsets(): void {
    VelaMap.shared().setInsets({ top: 0, bottom: this.panelHeight, left: 0, right: 0 });
  }

  private close(): void {
    VelaMap.shared().setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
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
                      SymbolGlyph(this.symbolFor(ri.item))
                        .fontSize(Size.icon)
                        .fontColor([AppColors.brand])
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
                    .onClick(() => {
                      VelaMap.shared().flyTo({ lat: ri.item.lat, lng: ri.item.lng }, 17);
                    })
                  }
                })
                .key((item: RouteStep) => `${item.index}_${item.instruction}_${item.distanceM}`)
                .virtualScroll()
            }
            .id('steps_list')
            .layoutWeight(1)
            .width('100%')
            .divider({ strokeWidth: 1, color: AppColors.divider, startMargin: Space.l })
          }
          .layoutWeight(6)
          .width('100%')
          .backgroundColor(AppColors.surface)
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
    .onHidden(() => { VelaMap.shared().setInsets({ top: 0, bottom: 0, left: 0, right: 0 }); })
  }
}
