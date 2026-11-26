import { AppColors, Radius, Space, Type } from '../theme/Theme';
import { IconButton, Icons } from '../kit/Kit';
import { LookTile } from '../components/layers/LookTile';
import { VelaMap } from '../map/VelaMap';
import { MapLook } from '../map/MapStyle';
import { SettingsStore } from '../model/SettingsStore';
import { ConfigurationConstant } from '@kit.AbilityKit';
import type { common } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

@ComponentV2
export struct LayersPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local look: string = 'vela';
  @Local buildings: boolean = true;
  @Local tileW: number = 56;

  aboutToAppear(): void {
    this.reload();
  }

  reload(): void {
    const s = SettingsStore.getInstance().get();
    this.look = s.mapLook;
    this.buildings = s.buildings3d;
  }

  systemDark(): boolean {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    return ctx.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
  }

  async pickLook(look: MapLook): Promise<void> {
    const store = SettingsStore.getInstance();
    this.look = look;
    VelaMap.shared().setLook(look, store.isDark(this.systemDark()));
    try {
      await store.setMapLook(look);
    } catch (e) {
      hilog.error(0x0001, 'Layers', 'save look failed: %{public}s', JSON.stringify(e));
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.layers_save_failed') });
      this.reload();
    }
  }

  async toggleBuildings(): Promise<void> {
    const store = SettingsStore.getInstance();
    const next = !this.buildings;
    this.buildings = next;
    VelaMap.shared().set3dBuildings(next);
    try {
      await store.setBuildings3d(next);
    } catch (e) {
      hilog.error(0x0001, 'Layers', 'save buildings failed: %{public}s', JSON.stringify(e));
      this.getUIContext().getPromptAction().showToast({ message: $r('app.string.layers_save_failed') });
      this.reload();
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.Bottom }) {
        Column() {
          Row() {
            Text($r('app.string.title_Layers'))
              .fontSize(Type.subtitle)
              .fontWeight(FontWeight.Bold)
              .fontColor(AppColors.textPrimary)
              .layoutWeight(1)
            IconButton({
              symbol: Icons.close,
              label: $r('app.string.kit_close'),
              eid: 'layers_close',
              onTap: () => { this.pathStack.pop(); }
            })
          }
          .width('100%')
          .constraintSize({ minHeight: 48 })

          Text($r('app.string.layers_map_type'))
            .fontSize(Type.secondary)
            .fontColor(AppColors.textSecondary)
            .margin({ top: Space.s, bottom: Space.s })
          Row({ space: Space.s }) {
            LookTile({ eid: 'look_vela', label: $r('app.string.look_vela'), chosen: this.look === 'vela', tileWidth: this.tileW,
              land: $r('app.color.layers_vela_land'), road: $r('app.color.layers_vela_road'),
              water: $r('app.color.layers_vela_water'), onPick: () => { this.pickLook('vela'); } })
            LookTile({ eid: 'look_bright', label: $r('app.string.look_bright'), chosen: this.look === 'bright', tileWidth: this.tileW,
              land: $r('app.color.layers_bright_land'), road: $r('app.color.layers_bright_road'),
              water: $r('app.color.layers_bright_water'), onPick: () => { this.pickLook('bright'); } })
            LookTile({ eid: 'look_positron', label: $r('app.string.look_positron'), chosen: this.look === 'positron', tileWidth: this.tileW,
              land: $r('app.color.layers_positron_land'), road: $r('app.color.layers_positron_road'),
              water: $r('app.color.layers_positron_water'), onPick: () => { this.pickLook('positron'); } })
            LookTile({ eid: 'look_fiord', label: $r('app.string.look_fiord'), chosen: this.look === 'fiord', tileWidth: this.tileW,
              land: $r('app.color.layers_fiord_land'), road: $r('app.color.layers_fiord_road'),
              water: $r('app.color.layers_fiord_water'), onPick: () => { this.pickLook('fiord'); } })
            LookTile({ eid: 'look_black', label: $r('app.string.look_black'), chosen: this.look === 'black', tileWidth: this.tileW,
              land: $r('app.color.layers_black_land'), road: $r('app.color.layers_black_road'),
              water: $r('app.color.layers_black_water'), onPick: () => { this.pickLook('black'); } })
          }
          .width('100%')
          .onAreaChange((o: Area, n: Area) => {
            const w = (Number(n.width) - 4 * Space.s) / 5;
            if (w > 0 && Math.abs(w - this.tileW) > 0.5) {
              this.tileW = w;
            }
          })

          Text($r('app.string.layers_map_details'))
            .fontSize(Type.secondary)
            .fontColor(AppColors.textSecondary)
            .margin({ top: Space.l, bottom: Space.s })
          Row() {
            Column({ space: Space.xs }) {
              SymbolGlyph(Icons.building)
                .fontSize(Space.xxl)
                .fontColor([this.buildings ? AppColors.brand : AppColors.iconSecondary])
              Text($r('app.string.layers_3d_buildings'))
                .fontSize(Type.caption)
                .fontColor(this.buildings ? AppColors.brand : AppColors.textPrimary)
            }
            .padding(Space.m)
            .borderWidth(Space.xs / 2)
            .borderColor(this.buildings ? AppColors.brand : Color.Transparent)
            .borderRadius(Radius.l)
            .backgroundColor(AppColors.field)
            .id('buildings_3d_tile')
            .onClick(() => { this.toggleBuildings(); })
          }
          .width('100%')
        }
        .width('100%')
        .padding({ left: Space.l, right: Space.l, top: Space.s, bottom: Space.xl })
        .backgroundColor($r('app.color.layers_panel'))
        .borderRadius({ topLeft: Radius.l, topRight: Radius.l })
        .alignItems(HorizontalAlign.Start)
        .onAreaChange((o: Area, n: Area) => {
          VelaMap.shared().setInsets({ top: 0, bottom: Number(n.height), left: 0, right: 0 });
        })
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .hideTitleBar(true)
    .mode(NavDestinationMode.DIALOG)
    .hitTestBehavior(HitTestMode.Transparent)
    .backgroundColor(Color.Transparent)
    .onShown(() => { this.reload(); })
    .onDisAppear(() => {
      VelaMap.shared().setInsets({ top: 0, bottom: 0, left: 0, right: 0 });
    })
    .id('page_Layers')
  }
}
