import { AppColors, Radius, Space, Type } from '../../theme/Theme';

@ComponentV2
export struct ResultCard {
  @Param index: number = 0;
  @Param name: string = '';
  @Param category: string = '';
  @Param distance: string = '';
  @Param address: string = '';
  @Event onTap: () => void = () => {};

  private meta(): string {
    if (this.category.length > 0 && this.distance.length > 0) {
      return `${this.category} · ${this.distance}`;
    }
    return this.category.length > 0 ? this.category : this.distance;
  }

  build() {
    Column({ space: Space.xs }) {
      Text(this.name)
        .id(`result_name_${this.index}`)
        .fontSize(Type.body)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppColors.textPrimary)
        .width('100%')
        .constraintSize({ minHeight: 24 })
      if (this.meta().length > 0) {
        Text(this.meta())
          .id(`result_category_${this.index}`)
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .width('100%')
      }
      if (this.address.length > 0) {
        Text(this.address)
          .id(`result_address_${this.index}`)
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .width('100%')
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
    }
    .alignItems(HorizontalAlign.Start)
    .padding(Space.m)
    .width('100%')
    .backgroundColor(AppColors.field)
    .borderRadius(Radius.m)
    .id(`result_card_${this.index}`)
    .onClick(() => { this.onTap(); })
  }
}
