// Screen "Saved": A page with the kit's app bar (back arrow, title Saved places): the Home row (id saved_home_row: a house symbol, Home, the place's name or Set home address) and the Work row (id saved_work_row, Set work address), each with a more button (saved_home_menu / saved_work_menu) opening a menu Change, Remove (Change picks it in Search); the section Saved places with the saved places newest first (saved_row_<i>: a bookmark symbol, the name (saved_name_<i>) and the address, a more button saved_menu_<i> with the menu Remove); the section Recent with the recent places (saved_recent_row_<i>, a menu Remove from history). A row opens Place over the map (the page pops first). With no saved place, No saved places yet (id empty_state) in the Saved places section.
// Keep the root id 'page_Saved', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct SavedPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Saved'), onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Saved
          Text('TODO(factory): implement Saved')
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
  }
}
