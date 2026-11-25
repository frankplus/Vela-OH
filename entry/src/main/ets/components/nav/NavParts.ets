// Smaller parts of Navigation: the round buttons of the right-hand column, the arrow, the Re-center pill, the
// arrival card.
import { Size, Space, Type } from '../../theme/Theme';
import { NavState } from '../../model/nav/NavModels';
import { SettingsStore } from '../../model/SettingsStore';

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
  // The platform's navigation arrow, blue over a larger white one that makes its edge.
  build() {
    Stack() {
      SymbolGlyph($r('sys.symbol.location_up_fill'))
        .fontSize(48)
        .fontColor([$r('app.color.navigation_arrow_edge')])
      SymbolGlyph($r('sys.symbol.location_up_fill'))
        .fontSize(38)
        .fontColor([$r('app.color.navigation_arrow')])
    }
    .width(48)
    .height(48)
    .alignContent(Alignment.Center)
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
