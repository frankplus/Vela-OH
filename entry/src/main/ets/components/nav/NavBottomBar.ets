// The bottom bar of Navigation: End, the remaining time and distance, Steps.
import { Icons } from '../../kit/Kit';
import { Size, Space, Type } from '../../theme/Theme';
import { NavState } from '../../model/nav/NavModels';
import { SettingsStore } from '../../model/SettingsStore';

@ComponentV2
export struct NavBottomBar {
  @Param @Require state: NavState;
  @Event onEnd: () => void = () => {
  };
  @Event onSteps: () => void = () => {
  };
  @Event onHeight: (h: number) => void = (h: number) => {
  };

  private summary(): string {
    const s = SettingsStore.getInstance();
    return `${s.formatDistance(this.state.remainingM)} · ${s.formatClock(this.state.etaMs)}`;
  }

  build() {
    Row({ space: Space.m }) {
      Stack() {
        SymbolGlyph(Icons.closeCircle)
          .fontSize(Size.icon + Space.s)
          .fontColor([$r('app.color.navigation_end_ring')])
      }
      .id('nav_end')
      .width(Size.button)
      .height(Size.button)
      .accessibilityText($r('app.string.navigation_end_label'))
      .onClick(() => { this.onEnd(); })

      Column({ space: Space.xs }) {
        Text(SettingsStore.getInstance().formatDuration(this.state.remainingS))
          .id('nav_time')
          .constraintSize({ minHeight: 24 })
          .fontSize(Type.display)
          .fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.navigation_bar_ink'))
        Text(this.summary())
          .id('nav_summary')
          .constraintSize({ minHeight: 24 })
          .fontSize(Type.secondary)
          .fontColor($r('app.color.navigation_bar_ink_soft'))
      }
      .layoutWeight(1)

      Stack() {
        SymbolGlyph(Icons.listView)
          .fontSize(Size.icon + Space.s)
          .fontColor([$r('app.color.navigation_bar_ink')])
      }
      .id('nav_steps')
      .width(Size.button)
      .height(Size.button)
      .accessibilityText($r('app.string.navigation_steps_label'))
      .onClick(() => { this.onSteps(); })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: Space.l, right: Space.l, top: Space.l, bottom: Space.xl })
    .backgroundColor($r('app.color.navigation_bar'))
    .borderRadius({ topLeft: 24, topRight: 24 })
    .id('nav_bar')
    .onAreaChange((o: Area, n: Area) => {
      this.onHeight(Number(n.height));
    })
  }
}
