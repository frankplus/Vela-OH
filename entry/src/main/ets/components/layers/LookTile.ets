import { AppColors, Radius, Space, Type } from '../../theme/Theme';

// One map type: a rounded swatch of the look's land, road and water, its name under it, ringed when chosen.
@ComponentV2
export struct LookTile {
  @Param eid: string = '';
  @Param label: ResourceStr = '';
  @Param land: Resource = $r('app.color.layers_vela_land');
  @Param road: Resource = $r('app.color.layers_vela_road');
  @Param water: Resource = $r('app.color.layers_vela_water');
  @Param chosen: boolean = false;
  @Param tileWidth: number = 60;
  @Event onPick: () => void = () => {};

  build() {
    Column({ space: Space.xs }) {
      Stack({ alignContent: Alignment.TopStart }) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(this.land)
        Column()
          .width('100%')
          .height('28%')
          .margin({ top: '62%' })
          .backgroundColor(this.water)
        Column()
          .width('100%')
          .height(Space.s)
          .margin({ top: '28%' })
          .backgroundColor(this.road)
      }
      .width('100%')
      .aspectRatio(1)
      .clip(true)
      .borderRadius(Radius.m)

      Text(this.label)
        .fontSize(Type.caption)
        .fontColor(this.chosen ? AppColors.brand : AppColors.textPrimary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
    }
    .width(this.tileWidth)
    .clip(true)
    .padding(Space.xs)
    .borderWidth(Space.xs / 2)
    .borderColor(this.chosen ? AppColors.brand : Color.Transparent)
    .borderRadius(Radius.l)
    .id(this.eid)
    .onClick(() => { this.onPick(); })
  }
}
