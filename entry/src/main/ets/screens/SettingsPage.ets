// Screen "Settings": A page with the kit's app bar (back arrow, title Settings, an info icon at its end, id open_about, accessibility text About), then one scrolling column (a Scroll, not a lazy list) grouped as Vela's sections. Appearance: Theme (id settings_theme, value id settings_theme_value: Follow system, Light or Dark), Units (id settings_units, value id settings_units_value: Imperial (miles, feet) or Metric (kilometers, meters)). Map: Map look (id settings_map_look, value id settings_map_look_value: Vela, Bright, Positron, Fiord, Black), 3D buildings (switch id settings_buildings_3d, hint Raised buildings at close zoom when the map is tilted. Turning this off can make panning smoother on older phones.), Keep north up (switch id settings_keep_north_up, hint The map never turns: two-finger rotation is off and drives stay north-up.), Where the map opens (id settings_start_view: Where I am, Where I left the map). Routes: Avoid tolls, Avoid highways, Avoid ferries (switches settings_avoid_tolls, settings_avoid_highways, settings_avoid_ferries), Bike routes prefer bike lanes and quiet streets (switch settings_bike_safe). Search: Category shortcuts (id settings_category_chips: Row, Hidden), Clear history (id settings_clear_history, hint Recent searches and recent places. Saved places stay.). Privacy: the line This version never contacts Google. Search, places and routes come from OpenStreetMap and other open services. (id settings_privacy_line). About (row id settings_about). A row with choices opens a dialog with them as radio rows; a choice applies at once.
// Keep the root id 'page_Settings', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct SettingsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Settings'), onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Settings
          Text('TODO(factory): implement Settings')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Settings')
  }
}
