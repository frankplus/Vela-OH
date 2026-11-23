// Screen "About": app name, version, port line, licence and the credits.
import { AppColors, Radius, Space, Type } from '../theme/Theme';
import { AppBar, SectionHeader } from '../kit/Kit';

@ComponentV2
export struct AboutPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  @Builder
  centerText(res: Resource, textId: string, size: Resource, color: Resource) {
    Text(res)
      .id(textId)
      .fontSize(size)
      .fontColor(color)
      .width('100%')
      .textAlign(TextAlign.Center)
      .constraintSize({ minHeight: 24 })
  }

  @Builder
  creditRow(res: Resource, rowId: string) {
    Text(res)
      .id(rowId)
      .fontSize(Type.body)
      .fontColor(AppColors.textPrimary)
      .width('100%')
      .constraintSize({ minHeight: 24 })
      .padding({ left: Space.l, right: Space.l, top: Space.m, bottom: Space.m })
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_About'), onBack: () => { this.pathStack.pop(); } })
          Scroll() {
            Column({ space: Space.s }) {
              Image($r('app.media.startIcon'))
                .width(72)
                .height(72)
                .borderRadius(Radius.l)
                .margin({ top: Space.xl })
              this.centerText($r('app.string.about_app_name'), 'about_title', Type.title, AppColors.textPrimary)
              this.centerText($r('app.string.about_version'), 'about_version', Type.secondary, AppColors.textSecondary)
              this.centerText($r('app.string.about_port'), 'about_port', Type.body, AppColors.textPrimary)
              this.centerText($r('app.string.about_licence'), 'about_licence', Type.secondary, AppColors.textSecondary)
              Column() {
                SectionHeader({ title: $r('app.string.about_credits') })
              }
              .width('100%')
              .margin({ top: Space.l })
              Column() {
                this.creditRow($r('app.string.about_credit_osm'), 'credit_osm')
                Divider().color(AppColors.divider).margin({ left: Space.l })
                this.creditRow($r('app.string.about_credit_openfreemap'), 'credit_openfreemap')
                Divider().color(AppColors.divider).margin({ left: Space.l })
                this.creditRow($r('app.string.about_credit_maplibre'), 'credit_maplibre')
                Divider().color(AppColors.divider).margin({ left: Space.l })
                this.creditRow($r('app.string.about_credit_photon'), 'credit_photon')
                Divider().color(AppColors.divider).margin({ left: Space.l })
                this.creditRow($r('app.string.about_credit_nominatim'), 'credit_nominatim')
                Divider().color(AppColors.divider).margin({ left: Space.l })
                this.creditRow($r('app.string.about_credit_fossgis'), 'credit_fossgis')
                Divider().color(AppColors.divider).margin({ left: Space.l })
                this.creditRow($r('app.string.about_credit_repo'), 'credit_repo')
              }
              .backgroundColor(AppColors.surface)
              .borderRadius(Radius.l)
              .width('100%')
            }
            .padding({ left: Space.l, right: Space.l, bottom: Space.xl })
            .width('100%')
          }
          .id('about_scroll')
          .align(Alignment.Top)
          .layoutWeight(1)
          .width('100%')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_About')
  }
}
