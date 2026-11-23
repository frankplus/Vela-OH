// Screen "Place": A panel over the map (dialog-mode, transparent outside it), sized to its content up to 85% of the screen, white with rounded top corners, scrolling inside. As Vela's place sheet without what only Google gives: the name, large (id place_name); at its right three round grey buttons: Save (id place_save, bookmark symbol, filled when saved, its label Save or Saved in id place_save_label), Share (id place_share) and Close (id place_close); the category and the distance (id place_category, e.g. Park · 3.2 km); the address line (id place_address) once known; action pills: Directions filled in teal (id place_directions), and tonal Call (id place_call) and Website (id place_website) only when the place has a phone or a website; rows with a leading symbol: the address (id place_address_row, a tap copies it to the pasteboard and shows the toast Address copied), the coordinates (id place_coordinates, 6 decimals), the phone, the website and the opening hours when the data has them; the rows Set as Home (id place_set_home) and Set as Work (id place_set_work). Its pin is on the map (kind place, selected; a dropped pin kind dropped) and the camera flies to it above the panel. A dropped pin shows Dropped pin until SearchStore.describe gives its street and number from Nominatim. On open the place is added to the recent places. Share starts the system's text share with SearchStore.shareText. Set as Home or Work calls SavedStore.setHome / setWork and shows the toast Set as Home / Set as Work. Close pops and clears its pin.
// Keep the root id 'page_Place', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct PlacePage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local routeParam: string = '';

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Place'), onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Place
          Text('TODO(factory): implement Place')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Place')
    .onReady((ctx: NavDestinationContext) => {
      this.routeParam = ctx.pathInfo.param as string;
    })
  }
}
