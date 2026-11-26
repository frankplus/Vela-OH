// The non-list states of the Results panel: loading, failed and empty.
import { AppColors, Size, Space, Type } from '../../theme/Theme';
import { Icons, TextButton } from '../../kit/Kit';

@ComponentV2
export struct ResultsLoading {
  build() {
    Row({ space: Space.m }) {
      LoadingProgress().id('results_loading').width(Size.icon).height(Size.icon).color(AppColors.brand)
      Text($r('app.string.results_loading_label')).fontSize(Type.body).fontColor(AppColors.textSecondary)
    }
    .padding(Space.l)
  }
}

@ComponentV2
export struct ResultsFailed {
  @Event onRetry: () => void = () => {};

  build() {
    Column({ space: Space.s }) {
      Text($r('app.string.results_error_text'))
        .id('results_error')
        .fontSize(Type.body)
        .fontColor(AppColors.textPrimary)
        .width('100%')
        .constraintSize({ minHeight: 24 })
      TextButton({
        label: $r('app.string.results_retry_label'), eid: 'results_retry',
        onTap: () => { this.onRetry(); }
      })
    }
    .alignItems(HorizontalAlign.Start)
    .padding(Space.l)
    .width('100%')
  }
}

@ComponentV2
export struct ResultsEmpty {
  @Param queryText: string = '';
  @Param zoomedOut: boolean = false;

  build() {
    Column({ space: Space.s }) {
      SymbolGlyph(Icons.search)
        .fontSize(Size.icon)
        .fontColor([AppColors.textSecondary])
      Text($r('app.string.results_empty_text', this.queryText))
        .id('results_empty')
        .fontSize(Type.subtitle)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppColors.textPrimary)
        .textAlign(TextAlign.Center)
        .width('100%')
        .constraintSize({ minHeight: 24 })
      Text(this.zoomedOut ? $r('app.string.results_zoom_hint') : $r('app.string.results_empty_hint'))
        .fontSize(Type.body)
        .fontColor(AppColors.textSecondary)
        .textAlign(TextAlign.Center)
        .width('100%')
    }
    .width('100%')
    .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.xl })
  }
}
