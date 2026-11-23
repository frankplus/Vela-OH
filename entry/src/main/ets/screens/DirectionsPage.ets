// Screen "Directions": A dialog-mode destination over the map with two parts and transparent between them. At the top a white card with rounded corners (Vela's dark card in dark mode): a back arrow (id directions_back, accessibility text Back), From (id directions_from: a hollow teal circle and Your location, or the place's name, or Choose start in grey when there is no start) and To (id directions_to: a red pin and the place's name), a dotted line between, and a swap button (id directions_swap, accessibility text Swap start and destination). A tap on From or To sets SearchStore.setPickTarget('from' or 'to') and opens Search. At the bottom a panel with rounded top corners: the mode as the title (Drive, Walk or Bike) with round buttons Route options (tune symbol, id directions_options, driving only), Share (id directions_share) and Close (id directions_close, accessibility text Close directions); the modes as tabs, each a symbol and its time (mode_drive / mode_walk / mode_bike, times in mode_drive_time / mode_walk_time / mode_bike_time, a dash until known), the selected one underlined in teal; the selected route: its time in teal large and its distance in brackets (id route_summary, e.g. 17 min (10.2 km)) and the line via <longest road> (id route_via); the routes as rows (route_row_<i>: time, distance, via), a tap selects one; a Steps pill (id directions_steps) and a Share pill. Finding the best route… (id directions_loading) while routing. On the map: the routes (setRoutes, the selected one blue over grey alternates), a start pin and the destination pin, the camera fit to the route between the card and the panel (setInsets top and bottom). Route options opens a dialog Route options with three switches Avoid tolls (id avoid_tolls_switch), Avoid highways (id avoid_highways_switch), Avoid ferries (id avoid_ferries_switch), bound to the settings; closing it routes again. No Start button. Back and close pop to Place and clear the routes.
// Keep the root id 'page_Directions', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct DirectionsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();
  @Local routeParam: string = '';

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Directions'), backId: 'directions_back', onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Directions
          Text('TODO(factory): implement Directions')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Directions')
    .onReady((ctx: NavDestinationContext) => {
      this.routeParam = ctx.pathInfo.param as string;
    })
  }
}
