// The search pill, the category chips and the layers/compass column drawn at the top of the map.
import { AppColors, Radius, Size, Space, Type } from '../../theme/Theme';
import { Icons } from '../../kit/Kit';
import { SearchStore } from '../../model/SearchStore';
import { CategoryChip, RoundMapButton } from './MapParts';

@ComponentV2
export struct MapTopControls {
  @Param chipsHidden: boolean = false;
  @Param compassShown: boolean = false;
  @Event onOpen: (name: string) => void = (name: string) => {};
  @Event onChip: (kind: string) => void = (kind: string) => {};
  @Event onCompass: () => void = () => {};
  private search: SearchStore = SearchStore.getInstance();

  build() {
    Column({ space: Space.s }) {
      Row() {
        Row({ space: Space.m }) {
          SymbolGlyph(Icons.search)
            .fontSize(Size.icon)
            .fontColor([AppColors.iconSecondary])
          Text($r('app.string.map_search_hint'))
            .fontSize(Type.body)
            .fontColor(AppColors.textSecondary)
            .layoutWeight(1)
        }
        .id('search_bar')
        .layoutWeight(1)
        .height(Size.button)
        .padding({ left: Space.l })
        .onClick(() => { this.onOpen('Search'); })

        Row() {
          SymbolGlyph(Icons.bookmark).fontSize(Size.icon).fontColor([AppColors.icon])
        }
        .id('saved_button')
        .width(Size.tap)
        .height(Size.tap)
        .justifyContent(FlexAlign.Center)
        .accessibilityText($r('app.string.map_saved_places'))
        .onClick(() => { this.onOpen('Saved'); })

        Row() {
          SymbolGlyph(Icons.settings).fontSize(Size.icon).fontColor([AppColors.icon])
        }
        .id('settings_button')
        .width(Size.tap)
        .height(Size.tap)
        .justifyContent(FlexAlign.Center)
        .accessibilityText($r('app.string.map_settings'))
        .onClick(() => { this.onOpen('Settings'); })
      }
      .width(`calc(100% - ${Space.m * 2}vp)`)
      .height(Size.button)
      .margin({ left: Space.m })
      .padding({ right: Space.s })
      .borderRadius(Radius.pill)
      .backgroundColor($r('app.color.map_overlay_surface'))
      .shadow({ radius: 8, color: AppColors.divider, offsetY: 2 })

      if (!this.chipsHidden) {
        Scroll() {
          Row({ space: Space.s }) {
            ForEach(this.search.chipKinds(), (kind: string) => {
              CategoryChip({
                kind: kind,
                label: this.search.categoryLabel(kind),
                onTap: () => { this.onChip(kind); }
              })
            }, (kind: string) => kind)
          }
          .padding({ top: Space.xs, bottom: Space.s, left: Space.m })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .align(Alignment.Start)
        .width('100%')
      }

      Row() {
        Blank()
        Column({ space: Space.s }) {
          RoundMapButton({
            symbol: $r('sys.symbol.rectangle_on_square'),
            label: $r('app.string.map_layers'),
            eid: 'layers_button',
            onTap: () => { this.onOpen('Layers'); }
          })
          if (this.compassShown) {
            RoundMapButton({
              symbol: $r('sys.symbol.compass'),
              label: $r('app.string.map_compass'),
              eid: 'compass',
              onTap: () => { this.onCompass(); }
            })
          }
        }
      }
      .width('100%')
      .padding({ left: Space.m, right: Space.m })
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .padding({ top: Space.xxl + Space.m })
    .hitTestBehavior(HitTestMode.Transparent)
  }
}
