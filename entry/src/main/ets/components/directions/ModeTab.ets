import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

@ComponentV2
export struct ModeTab {
  @Param eid: string = '';
  @Param timeId: string = '';
  @Param mode: string = 'drive';
  @Param selected: boolean = false;
  @Param time: string = '';
  @Param description: Resource = $r('app.string.directions_drive');
  @Event onTap: () => void = () => {};

  build() {
    Column() {
      Row({ space: Space.xs }) {
        SymbolGlyph(this.mode === 'drive' ? Icons.car : (this.mode === 'walk' ? Icons.person : $r('sys.symbol.bicycle')))
          .fontSize(Size.icon)
          .fontColor([this.selected ? AppColors.brand : AppColors.iconSecondary])
        Text(this.time.length > 0 ? this.time : $r('app.string.directions_dash'))
          .id(this.timeId)
          .fontSize(Type.secondary)
          .fontColor(this.selected ? AppColors.brand : AppColors.textSecondary)
          .constraintSize({ minWidth: Size.icon, minHeight: Space.l })
          .textAlign(TextAlign.Center)
      }
      .height(Size.button)
      .justifyContent(FlexAlign.Center)
      Column().width('100%').height(3).backgroundColor(this.selected ? AppColors.brand : Color.Transparent)
    }
    .id(this.eid)
    .layoutWeight(1)
    .accessibilityGroup(true)
    .accessibilityText(this.description)
    .accessibilityDescription(this.description)
    .onClick(() => { this.onTap(); })
  }
}
