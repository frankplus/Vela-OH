// The turn banner at the top of Navigation and the Then tab hanging under it.
import { Icons } from '../../kit/Kit';
import { Size, Space, Type } from '../../theme/Theme';
import { NavState } from '../../model/nav/NavModels';
import { SettingsStore } from '../../model/SettingsStore';
import { maneuverGlyph, ManeuverGlyph } from './NavSymbols';

@ComponentV2
export struct NavBanner {
  @Param @Require state: NavState;
  @Event onHeight: (h: number) => void = (h: number) => {
  };

  private glyph(): ManeuverGlyph {
    if (this.state.phase === 'rerouting') {
      return new ManeuverGlyph(Icons.refresh, 0);
    }
    return maneuverGlyph(this.state.maneuverType, this.state.maneuverModifier, this.state.stepIndex === 0);
  }

  private thenGlyph(): ManeuverGlyph {
    return maneuverGlyph(this.state.thenType, this.state.thenModifier, false);
  }

  build() {
    Column() {
      Row({ space: Space.m }) {
        Stack() {
          SymbolGlyph(this.glyph().symbol)
            .fontSize(Size.icon * 2)
            .fontColor([$r('app.color.navigation_banner_ink')])
            .rotate({ angle: this.glyph().angle })
        }
        .width(Size.button + Space.s)
        .height(Size.button + Space.s)
        .flexShrink(0)

        Column({ space: Space.xs }) {
          Text(SettingsStore.getInstance().formatDistance(this.state.distanceToManeuverM))
            .id('nav_distance')
            .width('100%')
            .constraintSize({ minHeight: 24 })
            .fontSize(Type.display)
            .fontWeight(FontWeight.Bold)
            .fontColor($r('app.color.navigation_banner_ink'))
          if (this.state.phase === 'rerouting') {
            Text($r('app.string.navigation_rerouting'))
              .id('nav_instruction')
              .width('100%')
              .constraintSize({ minHeight: 24 })
              .fontSize(Type.body)
              .fontColor($r('app.color.navigation_banner_ink'))
          } else {
            Text(this.state.instruction)
              .id('nav_instruction')
              .width('100%')
              .constraintSize({ minHeight: 24 })
              .maxLines(3)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .fontSize(Type.body)
              .fontColor($r('app.color.navigation_banner_ink'))
          }
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
      .padding({ left: Space.l, right: Space.l, top: Space.l, bottom: Space.l })
      .backgroundColor($r('app.color.navigation_banner'))
      .borderRadius(24)
      .id('nav_banner')

      if (this.state.thenShown) {
        Row({ space: Space.s }) {
          Text($r('app.string.navigation_then'))
            .fontSize(Type.secondary)
            .fontColor($r('app.color.navigation_banner_ink'))
          SymbolGlyph(this.thenGlyph().symbol)
            .fontSize(Size.icon)
            .fontColor([$r('app.color.navigation_banner_ink')])
            .rotate({ angle: this.thenGlyph().angle })
          Text(this.state.thenInstruction)
            .layoutWeight(1)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .fontSize(Type.secondary)
            .fontColor($r('app.color.navigation_banner_ink'))
        }
        .id('nav_then')
        .constraintSize({ minHeight: Size.tap })
        .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.s })
        .backgroundColor($r('app.color.navigation_banner'))
        .borderRadius({ bottomLeft: Space.l, bottomRight: Space.l })
        .margin({ left: Space.l })
        .alignSelf(ItemAlign.Start)
      }
    }
    .width('100%')
    .onAreaChange((o: Area, n: Area) => {
      this.onHeight(Number(n.height));
    })
  }
}
