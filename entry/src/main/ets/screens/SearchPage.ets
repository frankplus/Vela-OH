// Screen "Search": A page with no app bar title: at the top a row with a back arrow (id search_back, accessibility text Close search) and the text field (id search_input, hint Search, or Search for your home address / Search for your work address when picking Home or Work), focused with the keyboard up. With nothing typed: the Home row (id search_home_row: a house symbol, Home, and under it the place's name then its address (id search_home_subtitle), or Set home address) and the Work row (id search_work_row, id search_work_subtitle, Set work address); a tap on a set one opens Place, on an unset one picks it (pick mode home/work); when picking From, a Your location row (id search_your_location, which asks for location on its first tap); the section Saved with the saved places (saved_place_row_<i>); the section Recent searches with a Clear recent searches text button (id clear_recent_searches) and the recent searches (recent_search_<i>, the text, a clock symbol); the section Recent with the recent places (recent_place_row_<i>: name and address); and when all are empty the line Search for places, addresses and categories. (id search_empty_hint). From two characters, after a 320 ms pause, suggestions from SearchStore.suggest (suggestion_row_<i>, each with its name (suggestion_name_<i>), its address line and its distance when known, and an arrow at its end (suggestion_fill_<i>, accessibility text Put in search box) that puts its text in the field). A suggestion opens Place (replacing Search on the stack) and adds it to the recent places; the search key (Enter) adds the text to the recent searches, sets the query (SearchStore.setQuery), hides the keyboard and opens Results (replacing Search). When SearchStore.pickTarget() is from, to, home or work, a chosen place is returned instead: DirectionsStore.setFrom / setTo, or SavedStore.setHome / setWork, the target cleared, and Search pops back to where it was opened.
// Keep the root id 'page_Search', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct SearchPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Search'), backId: 'search_back', onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Search
          Text('TODO(factory): implement Search')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Search')
  }
}
