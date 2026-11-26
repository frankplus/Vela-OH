import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { Route } from '../../model/Route';

@ComponentV2
export struct RouteRows {
  @Param routes: Route[] = [];
  @Param selIdx: number = 0;
  @Param times: string[] = [];
  @Param distances: string[] = [];
  @Event onSelect: (i: number) => void = (i: number) => {};

  build() {
    Scroll() {
      Column() {
        ForEach(this.routes, (r: Route, i: number) => {
          Row({ space: Space.m }) {
            Text(this.times[i] ?? '').fontSize(Type.body)
              .fontColor(i === this.selIdx ? AppColors.brand : AppColors.textPrimary)
            Text(this.distances[i] ?? '').fontSize(Type.secondary)
              .fontColor(AppColors.textSecondary)
            Text($r('app.string.directions_via', r.via)).layoutWeight(1).fontSize(Type.secondary)
              .fontColor(AppColors.textSecondary).maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }
          .id(`route_row_${i}`)
          .width('100%')
          .height(Size.row)
          .backgroundColor(i === this.selIdx ? AppColors.brandSoft : Color.Transparent)
          .borderRadius(Radius.s)
          .padding({ left: Space.s, right: Space.s })
          .onClick(() => { this.onSelect(i); })
        }, (r: Route, i: number) => `${i}_${r.id}_${i === this.selIdx}_${this.times[i] ?? ''}_${this.distances[i] ?? ''}`)
      }
    }
    .align(Alignment.Top)
    .constraintSize({ maxHeight: Size.row * 3 })
  }
}
