import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

@ComponentV2
export struct PlaceInfoRow {
  @Param symbol: Resource = Icons.info;
  @Param text: ResourceStr = '';
  @Param eid: string = '';
  @Param rowId: string = '';
  @Param brand: boolean = false;
  @Event onTap: () => void = () => {};

  build() {
    Row({ space: Space.l }) {
      SymbolGlyph(this.symbol)
        .fontSize(Size.icon)
        .fontColor([this.brand ? AppColors.brand : AppColors.iconSecondary])
      Text(this.text)
        .id(this.eid)
        .layoutWeight(1)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .constraintSize({ minHeight: 24 })
    }
    .id(this.rowId.length > 0 ? this.rowId : `${this.eid}_wrap`)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.l })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.onTap(); })
  }
}
