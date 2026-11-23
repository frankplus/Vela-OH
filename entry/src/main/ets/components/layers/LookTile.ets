import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';

// One map type: a rounded swatch of the look's land, road and water, its name under it, ringed when chosen.
@ComponentV2
export struct LookTile {
  @Param eid: string = '';
  @Param label: ResourceStr = '';
  @Param land: Resource = $r('app.color.layers_vela_land');
  @Param road: Resource = $r('app.color.layers_vela_road');
  @Param water: Resource = $r('app.color.layers_vela_water');
  @Param chosen: boolean = false;
  @Event onPick: () => void = () => {};

  build() {
    Column({ space: Space.xs }) {
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width(Size.row)
          .height(Size.row)
          .backgroundColor(this.land)
        Column()
          .width(Size.row)
          .height(Space.l)
          .margin({ top: Space.xl + Space.s })
          .backgroundColor(this.water)
        Column()
          .width(Size.row)
          .height(Space.s)
          .margin({ top: Space.l })
          .backgroundColor(this.road)
      }
      .width(Size.row)
      .height(Size.row)
      .clip(true)
      .borderRadius(Radius.m)

      Text(this.label)
        .fontSize(Type.caption)
        .fontColor(this.chosen ? AppColors.brand : AppColors.textPrimary)
        .maxLines(1)
    }
    .padding(Space.xs)
    .borderWidth(Space.xs / 2)
    .borderColor(this.chosen ? AppColors.brand : Color.Transparent)
    .borderRadius(Radius.l)
    .id(this.eid)
    .onClick(() => { this.onPick(); })
  }
}
