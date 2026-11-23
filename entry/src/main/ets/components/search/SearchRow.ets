import { AppColors, Space, Type, Size } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

@ComponentV2
export struct SearchRow {
  @Param symbol: Resource = Icons.home;
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  @Param eid: string = '';
  @Param titleId: string = '';
  @Param subtitleId: string = '';
  @Param trailing: Resource | undefined = undefined;
  @Param trailingId: string = '';
  @Param trailingLabel: Resource = $r('app.string.search_put_in_box');
  @Event onTap: () => void = () => {};
  @Event onTrailing: () => void = () => {};

  build() {
    Row({ space: Space.m }) {
      SymbolGlyph(this.symbol)
        .fontSize(Size.icon)
        .fontColor([AppColors.iconSecondary])
      Column({ space: 2 }) {
        Text(this.title)
          .id(this.titleId)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ minHeight: 22 })
        if (this.subtitleId.length > 0 || `${this.subtitle}`.length > 0) {
          Text(this.subtitle)
            .id(this.subtitleId)
            .fontSize(Type.secondary)
            .fontColor(AppColors.textSecondary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ minHeight: 20 })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      if (this.trailing !== undefined) {
        Button({ type: ButtonType.Normal }) {
          SymbolGlyph(this.trailing as Resource)
            .fontSize(Size.icon)
            .fontColor([AppColors.icon])
        }
        .id(this.trailingId)
        .backgroundColor(Color.Transparent)
        .width(Size.tap)
        .height(Size.tap)
        .accessibilityText(this.trailingLabel)
        .onClick(() => { this.onTrailing(); })
      }
    }
    .id(this.eid)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.s, top: Space.xs, bottom: Space.xs })
    .onClick(() => { this.onTap(); })
  }
}
