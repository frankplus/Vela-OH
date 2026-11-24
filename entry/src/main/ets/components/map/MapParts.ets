// Parts of the home map's overlay: round map buttons, the category chips and the scale bar.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

/** The glyph of a category chip, by the kind SearchStore names it. */
export function chipSymbol(kind: string): Resource {
  if (kind === 'restaurants') {
    return Icons.food;
  } else if (kind === 'coffee') {
    return Icons.drink;
  } else if (kind === 'gas') {
    return Icons.energy;
  } else if (kind === 'groceries') {
    return Icons.cart;
  } else if (kind === 'things_to_do') {
    return Icons.star;
  } else if (kind === 'hotels') {
    return Icons.home;
  } else if (kind === 'bars') {
    return Icons.music;
  } else if (kind === 'pharmacy') {
    return Icons.heart;
  } else if (kind === 'parking') {
    return Icons.car;
  }
  return Icons.location;
}

/** A round white map button with a soft shadow. */
@ComponentV2
export struct RoundMapButton {
  @Param symbol: Resource = Icons.add;
  @Param label: Resource = $r('app.string.map_layers');
  @Param eid: string = '';
  @Param tint: Resource = AppColors.icon;
  @Event onTap: () => void = () => {};

  build() {
    Row() {
      SymbolGlyph(this.symbol)
        .fontSize(Size.icon)
        .fontColor([this.tint])
    }
    .width(Size.button)
    .height(Size.button)
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .borderRadius(Size.button / 2)
    .backgroundColor($r('app.color.map_overlay_surface'))
    .shadow({ radius: 6, color: AppColors.divider, offsetY: 2 })
    .accessibilityText(this.label)
    .id(this.eid)
    .onClick(() => { this.onTap(); })
  }
}

/** One light grey category pill. */
@ComponentV2
export struct CategoryChip {
  @Param kind: string = '';
  @Param label: ResourceStr = '';
  @Event onTap: () => void = () => {};

  build() {
    Row({ space: Space.s }) {
      SymbolGlyph(chipSymbol(this.kind))
        .fontSize(Size.icon)
        .fontColor([AppColors.iconSecondary])
      Text(this.label)
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .maxLines(1)
    }
    .height(Size.tap)
    .padding({ left: Space.m, right: Space.l })
    .borderRadius(Radius.pill)
    .backgroundColor($r('app.color.map_chip_surface'))
    .shadow({ radius: 4, color: AppColors.divider, offsetY: 1 })
    .id(`chip_${this.kind}`)
    .onClick(() => { this.onTap(); })
  }
}

/** The scale bar: its label above a line with end ticks. */
@ComponentV2
export struct ScaleBarView {
  @Param label: ResourceStr = '';
  @Param barWidth: number = 60;

  build() {
    Column({ space: Space.xs }) {
      Text(this.label)
        .id('scale_bar_label')
        .fontSize(Type.caption)
        .fontColor(AppColors.textPrimary)
        .constraintSize({ minHeight: 16, minWidth: 40 })
      Row()
        .id('scale_bar')
        .width(this.barWidth)
        .height(6)
        .border({
          width: { left: 2, right: 2, bottom: 2 },
          color: AppColors.textPrimary
        })
    }
    .alignItems(HorizontalAlign.Start)
  }
}
