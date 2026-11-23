import { AppColors, Radius, Space, Type } from '../theme/Theme';
import {
  AppBar, ChoiceRow, ConfirmDialog, ContentDialog, IconButton, Icons, ListRow, SectionHeader, ToggleRow
} from '../kit/Kit';
import { SettingsStore } from '../model/SettingsStore';
import { HistoryStore } from '../model/HistoryStore';
import { DirectionsStore } from '../model/DirectionsStore';
import { AppSettings } from '../model/AppSettings';
import { SettingsOpt, SettingsOptions } from '../components/settings/SettingsOptions';
import { hilog } from '@kit.PerformanceAnalysisKit';

@ComponentV2
export struct SettingsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local settings: AppSettings = SettingsStore.getInstance().get();
  @Local dialogShown: boolean = false;
  @Local dialogKind: string = 'theme';
  @Local clearShown: boolean = false;
  private store: SettingsStore = SettingsStore.getInstance();

  private toast(msg: Resource): void {
    this.getUIContext().getPromptAction().showToast({ message: msg });
  }

  private async run(job: () => Promise<void>): Promise<void> {
    try {
      await job();
    } catch (e) {
      hilog.error(0x0001, 'Settings', 'save failed: %{public}s', JSON.stringify(e));
      this.toast($r('app.string.settings_save_failed'));
    }
  }

  private openChoice(kind: string): void {
    this.dialogKind = kind;
    this.dialogShown = true;
  }

  private async pick(value: string): Promise<void> {
    const kind = this.dialogKind;
    this.dialogShown = false;
    await this.run(async () => { await SettingsOptions.apply(kind, value); });
  }

  private async clearHistory(): Promise<void> {
    this.clearShown = false;
    try {
      await HistoryStore.getInstance().clearAll();
      this.toast($r('app.string.settings_history_cleared'));
    } catch (e) {
      hilog.error(0x0001, 'Settings', 'clear failed: %{public}s', JSON.stringify(e));
      this.toast($r('app.string.settings_save_failed'));
    }
  }

  private async routeOption(job: () => Promise<void>): Promise<void> {
    await this.run(job);
    DirectionsStore.getInstance().invalidate();
  }

  @Builder
  barActions() {
    IconButton({
      symbol: Icons.info, label: $r('app.string.title_About'), eid: 'open_about',
      onTap: () => { this.pathStack.pushPathByName('About', ''); }
    })
  }

  @Builder
  choiceContent() {
    Column() {
      ForEach(SettingsOptions.optionsFor(this.dialogKind), (o: SettingsOpt) => {
        ChoiceRow({
          title: o.label,
          selected: SettingsOptions.currentFor(this.dialogKind) === o.value,
          eid: `settings_choice_${o.value}`,
          onTap: () => { this.pick(o.value); }
        })
      }, (o: SettingsOpt) => `${this.dialogKind}_${o.value}_${SettingsOptions.currentFor(this.dialogKind)}`)
    }
  }

  @Builder
  appearanceGroup() {
    SectionHeader({ title: $r('app.string.settings_section_appearance') })
    Column() {
      ListRow({
        title: $r('app.string.settings_theme'), value: this.store.themeName(this.settings.theme),
        valueId: 'settings_theme_value', eid: 'settings_theme', onTap: () => { this.openChoice('theme'); }
      })
      ListRow({
        title: $r('app.string.settings_units'),
        value: this.settings.units.length >= 0 ? this.store.unitsName() : '',
        valueId: 'settings_units_value', eid: 'settings_units', onTap: () => { this.openChoice('units'); }
      })
    }.backgroundColor(AppColors.surface).borderRadius(Radius.l)
  }

  @Builder
  mapGroup() {
    SectionHeader({ title: $r('app.string.settings_section_map') })
    Column() {
      ListRow({
        title: $r('app.string.settings_map_look'), value: this.store.lookName(this.settings.mapLook),
        valueId: 'settings_map_look_value', eid: 'settings_map_look', onTap: () => { this.openChoice('look'); }
      })
      ToggleRow({
        title: $r('app.string.settings_buildings_3d'), subtitle: $r('app.string.settings_buildings_3d_hint'),
        isOn: this.settings.buildings3d, eid: 'settings_buildings_3d',
        onChange: (on: boolean) => { this.run(async () => { await this.store.setBuildings3d(on); }); }
      })
      ToggleRow({
        title: $r('app.string.settings_keep_north_up'), subtitle: $r('app.string.settings_keep_north_up_hint'),
        isOn: this.settings.keepNorthUp, eid: 'settings_keep_north_up',
        onChange: (on: boolean) => { this.run(async () => { await this.store.setKeepNorthUp(on); }); }
      })
      ListRow({
        title: $r('app.string.settings_start_view'), value: this.store.startViewName(this.settings.startView),
        valueId: 'settings_start_view_value', eid: 'settings_start_view', onTap: () => { this.openChoice('start'); }
      })
    }.backgroundColor(AppColors.surface).borderRadius(Radius.l)
  }

  @Builder
  routesGroup() {
    SectionHeader({ title: $r('app.string.settings_section_routes') })
    Column() {
      ToggleRow({
        title: $r('app.string.settings_avoid_tolls'), isOn: this.settings.avoidTolls, eid: 'settings_avoid_tolls',
        onChange: (on: boolean) => { this.routeOption(async () => { await this.store.setAvoidTolls(on); }); }
      })
      ToggleRow({
        title: $r('app.string.settings_avoid_highways'), isOn: this.settings.avoidHighways,
        eid: 'settings_avoid_highways',
        onChange: (on: boolean) => { this.routeOption(async () => { await this.store.setAvoidHighways(on); }); }
      })
      ToggleRow({
        title: $r('app.string.settings_avoid_ferries'), isOn: this.settings.avoidFerries,
        eid: 'settings_avoid_ferries',
        onChange: (on: boolean) => { this.routeOption(async () => { await this.store.setAvoidFerries(on); }); }
      })
      ToggleRow({
        title: $r('app.string.settings_bike_safe'), isOn: this.settings.bikeSafe, eid: 'settings_bike_safe',
        onChange: (on: boolean) => { this.routeOption(async () => { await this.store.setBikeSafe(on); }); }
      })
    }.backgroundColor(AppColors.surface).borderRadius(Radius.l)
  }

  @Builder
  searchGroup() {
    SectionHeader({ title: $r('app.string.settings_section_search') })
    Column() {
      ListRow({
        title: $r('app.string.settings_category_chips'), value: this.store.chipsName(this.settings.categoryChips),
        valueId: 'settings_category_chips_value', eid: 'settings_category_chips',
        onTap: () => { this.openChoice('chips'); }
      })
      ListRow({
        title: $r('app.string.settings_clear_history'), subtitle: $r('app.string.settings_clear_history_hint'),
        eid: 'settings_clear_history', onTap: () => { this.clearShown = true; }
      })
    }.backgroundColor(AppColors.surface).borderRadius(Radius.l)
  }

  @Builder
  privacyGroup() {
    SectionHeader({ title: $r('app.string.settings_section_privacy') })
    Column() {
      Text($r('app.string.settings_privacy_line'))
        .id('settings_privacy_line')
        .fontSize(Type.secondary)
        .fontColor(AppColors.textSecondary)
        .width('100%')
        .constraintSize({ minHeight: 24 })
        .padding(Space.l)
      Divider().color(AppColors.divider).margin({ left: Space.l })
      ListRow({
        title: $r('app.string.title_About'), chevron: true, eid: 'settings_about',
        onTap: () => { this.pathStack.pushPathByName('About', ''); }
      })
    }.backgroundColor(AppColors.surface).borderRadius(Radius.l)
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({
            title: $r('app.string.title_Settings'),
            onBack: () => { this.pathStack.pop(); },
            actions: () => { this.barActions(); }
          })
          Scroll() {
            Column() {
              this.appearanceGroup()
              this.mapGroup()
              this.routesGroup()
              this.searchGroup()
              this.privacyGroup()
            }
            .width('100%')
            .padding({ left: Space.l, right: Space.l, bottom: Space.xl })
            .alignItems(HorizontalAlign.Start)
          }
          .id('settings_scroll')
          .layoutWeight(1)
          .align(Alignment.Top)
          .scrollBar(BarState.Off)
        }
        .width('100%')
        .height('100%')

        ContentDialog({
          shown: this.dialogShown,
          title: SettingsOptions.titleFor(this.dialogKind),
          showCancel: false,
          onClose: () => { this.dialogShown = false; },
          content: () => { this.choiceContent(); }
        })
        ConfirmDialog({
          shown: this.clearShown,
          title: $r('app.string.settings_clear_title'),
          message: $r('app.string.settings_clear_message'),
          confirmLabel: $r('app.string.settings_clear_confirm'),
          destructive: true,
          onConfirm: () => { this.clearHistory(); },
          onCancel: () => { this.clearShown = false; }
        })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Settings')
  }
}
