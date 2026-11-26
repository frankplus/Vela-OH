// Smaller parts of Navigation: the round buttons of the right-hand column, the arrow, the Re-center pill, the
// arrival card.
import { Size, Space, Type } from '../../theme/Theme';
import { NavState } from '../../model/nav/NavModels';
import { SettingsStore } from '../../model/SettingsStore';

/** The arrow's box, vp: the 56 vp arrowhead centred in it with room for the edge and the shadow. */
export const NAV_ARROW_BOX: number = 80;

/** A round button in the bar's colours; glyphId names the glyph itself (the mute button's state). */
@ComponentV2
export struct NavRoundButton {
  @Param @Require symbol: Resource;
  @Param eid: string = '';
  @Param glyphId: string = '';
  @Param @Require label: Resource;
  @Param angle: number = 0;
  @Event onTap: () => void = () => {
  };

  build() {
    Stack() {
      SymbolGlyph(this.symbol)
        .id(this.glyphId)
        .fontSize(Size.icon)
        .fontColor([$r('app.color.navigation_bar_ink')])
        .rotate({ angle: this.angle })
    }
    .id(this.eid)
    .width(Size.button)
    .height(Size.button)
    .borderRadius(Size.button / 2)
    .backgroundColor($r('app.color.navigation_bar'))
    .accessibilityText(this.label)
    .onClick(() => { this.onTap(); })
  }
}

/** The pill that replaces the speed while the camera is detached. */
@ComponentV2
export struct NavRecenter {
  @Event onTap: () => void = () => {
  };

  build() {
    Button($r('app.string.navigation_recenter'))
      .id('nav_recenter')
      .height(Size.tap)
      .fontSize(Type.body)
      .fontColor($r('app.color.navigation_pill_ink'))
      .backgroundColor($r('app.color.navigation_pill'))
      .borderRadius(Size.tap / 2)
      .onClick(() => { this.onTap(); })
  }
}

/** The car: a blue arrow with a white edge, pointing up before the overlay turns it. */
@ComponentV2
export struct NavArrow {
  build() {
    // Path commands are px: built from vp with vp2px, so the arrowhead (56 vp tall) has that size on every density.
    Stack() {
      // The soft shadow: the same head, wider and blurred, a little lower.
      Path()
        .width(NAV_ARROW_BOX)
        .height(NAV_ARROW_BOX)
        .commands(this.arrowCommands())
        .fill($r('app.color.navigation_arrow_shadow'))
        .stroke($r('app.color.navigation_arrow_shadow'))
        .strokeWidth(6)
        .strokeLineJoin(LineJoinStyle.Round)
        .blur(4)
        .offset({ x: 0, y: 2 })
      Path()
        .width(NAV_ARROW_BOX)
        .height(NAV_ARROW_BOX)
        .commands(this.arrowCommands())
        .fill($r('app.color.navigation_arrow'))
        .stroke($r('app.color.navigation_arrow_edge'))
        .strokeWidth(3)
        .strokeLineJoin(LineJoinStyle.Round)
    }
    .width(NAV_ARROW_BOX)
    .height(NAV_ARROW_BOX)
  }

  private arrowCommands(): string {
    const ui: UIContext = this.getUIContext();
    const pts: number[][] = [[40, 12], [65, 68], [40, 55], [15, 68]];
    let cmd: string = '';
    for (let i = 0; i < pts.length; i++) {
      cmd += `${i === 0 ? 'M' : 'L'} ${ui.vp2px(pts[i][0])} ${ui.vp2px(pts[i][1])} `;
    }
    return cmd + 'Z';
  }
}

/** The arrival card that replaces the banner. */
@ComponentV2
export struct NavArrival {
  @Param @Require state: NavState;
  @Event onDone: () => void = () => {
  };

  private trip(): string {
    const s = SettingsStore.getInstance();
    return `${s.formatDuration(this.state.tripS)} · ${s.formatDistance(this.state.tripM)}`;
  }

  build() {
    Column({ space: Space.xs }) {
      Text($r('app.string.navigation_arrived'))
        .id('nav_arrived_title')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.display)
        .fontWeight(FontWeight.Bold)
        .fontColor($r('app.color.navigation_banner_ink'))
      Text(this.state.destName)
        .id('nav_arrived_name')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.body)
        .fontWeight(FontWeight.Medium)
        .fontColor($r('app.color.navigation_banner_ink'))
      Text(this.state.destAddress)
        .id('nav_arrived_address')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.secondary)
        .fontColor($r('app.color.navigation_banner_ink'))
      Text(this.trip())
        .id('nav_arrived_trip')
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .fontSize(Type.secondary)
        .fontColor($r('app.color.navigation_banner_ink'))
      Button($r('app.string.navigation_done'))
        .id('nav_done')
        .height(Size.button)
        .margin({ top: Space.s })
        .fontColor($r('app.color.navigation_pill_ink'))
        .backgroundColor($r('app.color.navigation_pill'))
        .onClick(() => { this.onDone(); })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
    .padding(Space.l)
    .backgroundColor($r('app.color.navigation_banner'))
    .borderRadius(24)
    .id('nav_arrived')
  }
}
