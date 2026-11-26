import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';

/**
 * Settings rows a little tighter than the kit's, so the groups the flows read (Diagnostics, Navigation and the
 * first Map rows) are all on the first screen: the walker taps only what is on screen. A title stays on one line;
 * a hint wraps to three lines at most, in full, and the row grows with it.
 */
@ComponentV2
export struct CompactHeader {
  @Param title: ResourceStr = '';

  build() {
    Text(this.title)
      .fontSize(Type.caption)
      .fontWeight(FontWeight.Medium)
      .fontColor(AppColors.textSecondary)
      .width('100%')
      .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.xs })
  }
}

@ComponentV2
export struct CompactListRow {
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  @Param value: ResourceStr = '';
  @Param chevron: boolean = false;
  @Param eid: string = '';
  @Param valueId: string = '';
  @Event onTap: () => void = () => {
  };

  build() {
    Row({ space: Space.m }) {
      Column() {
        Text(this.title)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        if (this.subtitle !== '') {
          Text(this.subtitle)
            .fontSize(Type.caption)
            .fontColor(AppColors.textSecondary)
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      if (this.value !== '') {
        Text(this.value)
          .id(this.valueId)
          .fontSize(Type.secondary)
          .fontColor(AppColors.textSecondary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .textAlign(TextAlign.End)
          .constraintSize({ maxWidth: '50%' })
      }
      if (this.chevron) {
        SymbolGlyph(Icons.chevronRight)
          .fontSize(Size.icon - 4)
          .fontColor([AppColors.iconSecondary])
      }
    }
    .id(this.eid)
    .alignItems(VerticalAlign.Center)
    .width('100%')
    .constraintSize({ minHeight: Size.button })
    .padding({ left: Space.l, right: Space.l, top: this.subtitle !== '' ? Space.s : Space.xs,
      bottom: this.subtitle !== '' ? Space.s : Space.xs })
    .onClick(() => {
      this.onTap();
    })
  }
}

@ComponentV2
export struct CompactToggleRow {
  @Param title: ResourceStr = '';
  @Param subtitle: ResourceStr = '';
  @Param isOn: boolean = false;
  @Param eid: string = '';
  @Event onChange: (isOn: boolean) => void = (isOn: boolean) => {
  };

  build() {
    Row({ space: Space.m }) {
      Column() {
        Text(this.title)
          .fontSize(Type.body)
          .fontColor(AppColors.textPrimary)
          .maxLines(1)
          .minFontSize(11)
          .maxFontSize(Type.body)
          .heightAdaptivePolicy(TextHeightAdaptivePolicy.MAX_LINES_FIRST)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        if (this.subtitle !== '') {
          Text(this.subtitle)
            .fontSize(Type.caption)
            .fontColor(AppColors.textSecondary)
            .maxLines(3)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .width('100%')
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Toggle({ type: ToggleType.Switch, isOn: this.isOn })
        .id(this.eid)
        .size({ width: Size.switchWidth, height: Size.switchHeight })
        .selectedColor(AppColors.brand)
        .responseRegion({
          x: -Space.s, y: -Space.m, width: Size.switchWidth + 2 * Space.s, height: Size.switchHeight + 2 * Space.m
        })
        .onChange((isOn: boolean) => {
          if (isOn !== this.isOn) {
            this.onChange(isOn);
          }
        })
    }
    .alignItems(VerticalAlign.Center)
    .width('100%')
    .constraintSize({ minHeight: Size.button })
    .padding({ left: Space.l, right: Space.l, top: this.subtitle !== '' ? Space.s : Space.xs,
      bottom: this.subtitle !== '' ? Space.s : Space.xs })
    .onClick(() => {
      this.onChange(!this.isOn);
    })
  }
}
