import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';

@ComponentV2
export struct FromToCard {
  @Param fromText: ResourceStr = '';
  @Param toText: ResourceStr = '';
  @Param noStart: boolean = true;
  @Event onBack: () => void = () => {};
  @Event onFrom: () => void = () => {};
  @Event onTo: () => void = () => {};
  @Event onSwap: () => void = () => {};
  @Event onHeight: (h: number) => void = (h: number) => {};

  build() {
    Row({ space: Space.s }) {
      IconButton({ symbol: Icons.back, label: $r('app.string.directions_back_label'), eid: 'directions_back',
        onTap: () => { this.onBack(); } })
      Row({ space: Space.s }) {
        Column() {
          SymbolGlyph(Icons.circle).fontSize(Size.icon).fontColor([AppColors.brand])
          Column({ space: Space.xs }) {
            ForEach([0, 1, 2, 3], (n: number) => {
              Column().width(3).height(3).borderRadius(2).backgroundColor(AppColors.iconSecondary)
            }, (n: number) => `${n}`)
          }
          .margin({ top: Space.xs, bottom: Space.xs })
          SymbolGlyph(Icons.location).fontSize(Size.icon).fontColor([AppColors.danger])
        }
        .width(Size.icon)
        Column() {
          Text(this.fromText)
            .id('directions_from')
            .width('100%')
            .constraintSize({ minHeight: Size.button })
            .fontSize(Type.body)
            .fontColor(this.noStart ? AppColors.textSecondary :AppColors.textPrimary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .onClick(() => { this.onFrom(); })
          Text(this.toText)
            .id('directions_to')
            .width('100%')
            .constraintSize({ minHeight: Size.button })
            .fontSize(Type.body)
            .fontColor(AppColors.textPrimary)
            .maxLines(2)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .onClick(() => { this.onTo(); })
        }
        .layoutWeight(1)
      }
      .layoutWeight(1)
      IconButton({ symbol: $r('sys.symbol.swap'), label: $r('app.string.directions_swap_label'), eid: 'directions_swap',
        onTap: () => { this.onSwap(); } })
    }
    .width('100%')
    .padding(Space.s)
    .backgroundColor($r('app.color.directions_fill'))
    .borderRadius(Radius.l)
    .shadow({ radius: Space.s, color: AppColors.scrim })
    .onAreaChange((o: Area, n: Area) => {
      this.onHeight(Number(n.height));
    })
  }
}
