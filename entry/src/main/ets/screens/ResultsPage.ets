// Screen "Results": A panel over the map (dialog-mode NavDestination, transparent outside the panel so the map still pans): a white panel at the bottom with rounded top corners, about half the screen. Its header: the query as the title (id results_title; for a chip its category name, e.g. Coffee) and a round close button (id results_close, accessibility text Close search results). Under it the results as cards (result_card_<i>): the name (result_name_<i>, bold), the category, the distance when known, the address. On open it runs SearchStore.runQuery(), puts a result pin for each on the map (setPins, kind result), sets the bottom inset to the panel's height and fits the camera to them above the panel. A card, or a tap on a pin, opens Place for it with its pin drawn selected. After the map was moved (onCameraIdle after a gesture) a pill Search this area (id search_this_area) floats above the panel and runs the query again for the view. While it runs, a progress indicator (id results_loading). Closing clears the pins and the inset.
// Keep the root id 'page_Results', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct ResultsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Results'), onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Results
          Text('TODO(factory): implement Results')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Results')
  }
}
