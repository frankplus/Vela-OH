import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';

@ComponentV2
export struct SavedRow {
  @Param symbol: Resource = Icons.bookmark;
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  @Param dim: boolean = false;
  @Param showMenu: boolean = true;
  @Param showChange: boolean = false;
  @Param removeLabel: Resource = $r('app.string.saved_remove');
  @Param rowId: string = '';
  @Param titleId: string = '';
  @Param subtitleId: string = '';
  @Param menuId: string = '';
  @Local menuShown: boolean = false;
  @Event onTap: () => void = () => {};
  @Event onChange: () => void = () => {};
  @Event onRemove: () => void = () => {};

  @Builder
  menu() {
    Menu() {
      if (this.showChange) {
        MenuItem({ content: $r('app.string.saved_change') })
          .onClick(() => { this.onChange(); })
      }
      MenuItem({ content: this.removeLabel })
        .onClick(() => { this.onRemove(); })
    }
  }

  build() {
    Row({ space: Space.m }) {
      SymbolGlyph(this.symbol)
        .fontSize(Size.icon)
        .fontColor([AppColors.brand])
      Column() {
        Text(this.title)
          .id(this.titleId)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
          .constraintSize({ minHeight: 24 })
        if (this.subtitle !== '') {
          Text(this.subtitle)
            .id(this.subtitleId)
            .fontSize(Type.secondary)
            .fontColor(this.dim ? AppColors.textTertiary : AppColors.textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .constraintSize({ minHeight: 20 })
        }
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)
      if (this.showMenu) {
        IconButton({
          symbol: Icons.more,
          label: $r('app.string.saved_more'),
          eid: this.menuId,
          onTap: () => { this.menuShown = true; }
        })
          .accessibilityText($r('app.string.saved_more'))
          .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; } })
      }
    }
    .id(this.rowId)
    .width('100%')
    .constraintSize({ minHeight: Size.row })
    .padding({ left: Space.l, right: Space.s, top: Space.s, bottom: Space.s })
    .alignItems(VerticalAlign.Center)
    .onClick(() => { this.onTap(); })
  }
}
