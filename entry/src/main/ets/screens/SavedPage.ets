// Screen "Saved": Home and Work, saved places and recent places.
import { AppColors, Radius, Space, Type } from '../theme/Theme';
import { AppBar, Icons, SectionHeader } from '../kit/Kit';
import { SavedRow } from '../components/saved/SavedRow';
import { SavedStore } from '../model/SavedStore';
import { HistoryStore } from '../model/HistoryStore';
import { SearchStore } from '../model/SearchStore';
import { SavedPlace } from '../model/SavedPlace';
import { RecentPlace } from '../model/RecentPlace';
import { hilog } from '@kit.PerformanceAnalysisKit';

@ComponentV2
export struct SavedPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local home: SavedPlace | null = null;
  @Local work: SavedPlace | null = null;
  @Local saved: SavedPlace[] = [];
  @Local recents: RecentPlace[] = [];

  aboutToAppear(): void {
    this.reload();
  }

  reload(): void {
    this.home = SavedStore.getInstance().home();
    this.work = SavedStore.getInstance().work();
    this.saved = SavedStore.getInstance().list().slice();
    this.recents = HistoryStore.getInstance().recentPlaces().slice();
  }

  fail(e: Object): void {
    hilog.error(0x0001, 'Saved', 'update failed: %{public}s', JSON.stringify(e));
    this.getUIContext().getPromptAction().showToast({ message: $r('app.string.saved_failed') });
  }

  openPlace(id: string): void {
    this.pathStack.pop();
    this.pathStack.pushPathByName('Place', id);
  }

  pick(target: string): void {
    SearchStore.getInstance().setPickTarget(target);
    this.pathStack.pushPathByName('Search', '');
  }

  async removeSaved(id: string): Promise<void> {
    try {
      await SavedStore.getInstance().remove(id);
      this.reload();
    } catch (e) {
      this.fail(e as Object);
    }
  }

  async removeRecent(id: string): Promise<void> {
    try {
      await HistoryStore.getInstance().removePlace(id);
      this.reload();
    } catch (e) {
      this.fail(e as Object);
    }
  }

  async clearSlot(isHome: boolean): Promise<void> {
    try {
      if (isHome) {
        await SavedStore.getInstance().clearHome();
      } else {
        await SavedStore.getInstance().clearWork();
      }
      this.reload();
    } catch (e) {
      this.fail(e as Object);
    }
  }

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Saved'), onBack: () => { this.pathStack.pop(); } })
          Scroll() {
            Column({ space: Space.s }) {
              Column() {
                SavedRow({
                  symbol: Icons.home,
                  title: $r('app.string.saved_home'),
                  subtitle: this.home !== null ? this.home.name : $r('app.string.saved_set_home'),
                  dim: this.home === null,
                  showMenu: this.home !== null,
                  showChange: true,
                  rowId: 'saved_home_row',
                  titleId: 'saved_home_title',
                  subtitleId: 'saved_home_subtitle',
                  menuId: 'saved_home_menu',
                  onTap: () => {
                    if (this.home !== null) {
                      this.openPlace(SavedStore.getInstance().toPlace(this.home).id);
                    } else {
                      this.pick('home');
                    }
                  },
                  onChange: () => { this.pick('home'); },
                  onRemove: () => { this.clearSlot(true); }
                })
                Divider().color(AppColors.divider).margin({ left: Space.l })
                SavedRow({
                  symbol: Icons.calendar,
                  title: $r('app.string.saved_work'),
                  subtitle: this.work !== null ? this.work.name : $r('app.string.saved_set_work'),
                  dim: this.work === null,
                  showMenu: this.work !== null,
                  showChange: true,
                  rowId: 'saved_work_row',
                  titleId: 'saved_work_title',
                  subtitleId: 'saved_work_subtitle',
                  menuId: 'saved_work_menu',
                  onTap: () => {
                    if (this.work !== null) {
                      this.openPlace(SavedStore.getInstance().toPlace(this.work).id);
                    } else {
                      this.pick('work');
                    }
                  },
                  onChange: () => { this.pick('work'); },
                  onRemove: () => { this.clearSlot(false); }
                })
              }
              .backgroundColor(AppColors.surface)
              .borderRadius(Radius.l)

              SectionHeader({ title: $r('app.string.saved_section_saved') })
              if (this.saved.length === 0) {
                Text($r('app.string.saved_none'))
                  .id('empty_state')
                  .fontSize(Type.body)
                  .fontColor(AppColors.textSecondary)
                  .width('100%')
                  .textAlign(TextAlign.Center)
                  .constraintSize({ minHeight: 48 })
                  .padding({ top: Space.m, bottom: Space.m })
              } else {
                Column() {
                  ForEach(this.saved, (item: SavedPlace, index: number) => {
                    if (index > 0) {
                      Divider().color(AppColors.divider).margin({ left: Space.l })
                    }
                    SavedRow({
                      symbol: Icons.bookmark,
                      title: item.name,
                      subtitle: item.address,
                      rowId: `saved_row_${index}`,
                      titleId: `saved_name_${index}`,
                      subtitleId: `saved_address_${index}`,
                      menuId: `saved_menu_${index}`,
                      onTap: () => { this.openPlace(SavedStore.getInstance().toPlace(item).id); },
                      onRemove: () => { this.removeSaved(item.id); }
                    })
                  }, (item: SavedPlace, index: number) => `${index}_${item.id}_${item.name}_${item.address}`)
                }
                .backgroundColor(AppColors.surface)
                .borderRadius(Radius.l)
              }

              if (this.recents.length > 0) {
                SectionHeader({ title: $r('app.string.saved_section_recent') })
                Column() {
                  ForEach(this.recents, (item: RecentPlace, index: number) => {
                    if (index > 0) {
                      Divider().color(AppColors.divider).margin({ left: Space.l })
                    }
                    SavedRow({
                      symbol: Icons.history,
                      title: item.name,
                      subtitle: item.address,
                      removeLabel: $r('app.string.saved_remove_history'),
                      rowId: `saved_recent_row_${index}`,
                      titleId: `saved_recent_name_${index}`,
                      subtitleId: `saved_recent_address_${index}`,
                      menuId: `saved_recent_menu_${index}`,
                      onTap: () => { this.openPlace(HistoryStore.getInstance().toPlace(item).id); },
                      onRemove: () => { this.removeRecent(item.id); }
                    })
                  }, (item: RecentPlace, index: number) => `${index}_${item.id}_${item.name}_${item.address}`)
                }
                .backgroundColor(AppColors.surface)
                .borderRadius(Radius.l)
              }
            }
            .width('100%')
            .padding({ left: Space.l, right: Space.l, bottom: Space.l })
          }
          .id('saved_list')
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
    .id('page_Saved')
    .onShown(() => { this.reload(); })
  }
}
