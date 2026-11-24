// The place's name with its three round grey buttons: Save, Share and Close.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { IconButton, Icons } from '../../kit/Kit';

@ComponentV2
export struct PlaceHeader {
  @Param name: ResourceStr = '';
  @Param saved: boolean = false;
  @Event onSave: () => void = () => {};
  @Event onShare: () => void = () => {};
  @Event onClose: () => void = () => {};

  build() {
    Row({ space: Space.s }) {
      Text(this.name)
        .id('place_name')
        .layoutWeight(1)
        .fontSize(Type.title)
        .fontWeight(FontWeight.Bold)
        .maxLines(2)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(AppColors.textPrimary)
        .constraintSize({ minHeight: 24 })
      Column() {
        Stack() {
          IconButton({
            symbol: this.saved ? Icons.bookmarkFilled : Icons.bookmark,
            label: this.saved ? $r('app.string.place_saved') : $r('app.string.place_save'),
            eid: 'place_save',
            tint: this.saved ? AppColors.brand : AppColors.icon,
            onTap: () => { this.onSave(); }
          })
        }
        .width(Size.tap)
        .height(Size.tap)
        .borderRadius(Radius.pill)
        .backgroundColor(AppColors.field)
        Text(this.saved ? $r('app.string.place_saved') : $r('app.string.place_save'))
          .id('place_save_label')
          .fontSize(Type.caption)
          .fontColor(AppColors.textSecondary)
          .constraintSize({ minHeight: 16 })
      }
      Column() {
        Stack() {
          IconButton({
            symbol: Icons.share,
            label: $r('app.string.place_share'),
            eid: 'place_share',
            onTap: () => { this.onShare(); }
          })
        }
        .width(Size.tap)
        .height(Size.tap)
        .borderRadius(Radius.pill)
        .backgroundColor(AppColors.field)
        Text($r('app.string.place_share'))
          .fontSize(Type.caption)
          .fontColor(AppColors.textSecondary)
          .constraintSize({ minHeight: 16 })
      }
      Column() {
        Stack() {
          IconButton({
            symbol: Icons.close,
            label: $r('app.string.place_close'),
            eid: 'place_close',
            onTap: () => { this.onClose(); }
          })
        }
        .width(Size.tap)
        .height(Size.tap)
        .borderRadius(Radius.pill)
        .backgroundColor(AppColors.field)
        Text($r('app.string.place_close'))
          .fontSize(Type.caption)
          .fontColor(AppColors.textSecondary)
          .constraintSize({ minHeight: 16 })
      }
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }
}
