// The Home or Work row of the Saved screen, with its more button and its menu Change, Remove.
import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';

@ComponentV2
export struct SlotRow {
  @Param isHome: boolean = true;
  @Param placeName: string = '';
  @Local menuShown: boolean = false;
  @Event onTap: () => void = () => {};
  @Event onChange: () => void = () => {};
  @Event onRemove: () => void = () => {};

  @Builder
  menu() {
    Menu() {
      MenuItem({ content: $r('app.string.saved_change') })
        .onClick(() => { this.onChange(); })
      MenuItem({ content: $r('app.string.saved_remove') })
        .onClick(() => { this.onRemove(); })
    }
  }

  build() {
    Row({ space: Space.s }) {
      Row({ space: Space.m }) {
        SymbolGlyph(this.isHome ? Icons.home : Icons.work)
          .fontSize(Size.icon)
          .fontColor([AppColors.brand])
        Column() {
          Text(this.isHome ? $r('app.string.saved_home') : $r('app.string.saved_work'))
            .id(this.isHome ? 'saved_home_title' : 'saved_work_title')
            .fontSize(Type.body)
            .fontColor(AppColors.textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .constraintSize({ minHeight: 24 })
          Text(this.placeName !== '' ? this.placeName :
            (this.isHome ? $r('app.string.saved_set_home') : $r('app.string.saved_set_work')))
            .id(this.isHome ? 'saved_home_subtitle' : 'saved_work_subtitle')
            .fontSize(Type.secondary)
            .fontColor(this.placeName !== '' ? AppColors.textSecondary : AppColors.textTertiary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
            .constraintSize({ minHeight: 20 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Start)
      }
      .id(this.isHome ? 'saved_home_row' : 'saved_work_row')
      .layoutWeight(1)
      .constraintSize({ minHeight: Size.row })
      .alignItems(VerticalAlign.Center)
      .onClick(() => { this.onTap(); })

      if (this.isHome) {
        IconButton({
          symbol: Icons.more,
          label: $r('app.string.saved_more_home'),
          eid: 'saved_home_menu',
          onTap: () => { this.menuShown = true; }
        })
          .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; } })
      } else {
        IconButton({
          symbol: Icons.more,
          label: $r('app.string.saved_more_work'),
          eid: 'saved_work_menu',
          onTap: () => { this.menuShown = true; }
        })
          .bindMenu(this.menuShown, this.menu, { onDisappear: () => { this.menuShown = false; } })
      }
    }
    .width('100%')
    .padding({ left: Space.l, right: Space.s, top: Space.s, bottom: Space.s })
    .alignItems(VerticalAlign.Center)
  }
}
