// Screen "Map": The map, full size (the base's MapView, id map_view), with no app bar, and over it: at the top the search bar, a white pill with a search glyph and the hint Search (id search_bar), the saved-places button (bookmark symbol, id saved_button, accessibility text Saved places) and the settings button (gear symbol, id settings_button, accessibility text Settings) at its end; under it a horizontally scrolling row of category chips, light grey pills each with its glyph and its name (Restaurants, Coffee, Gas, Groceries, Things to do, Hotels, Bars, Pharmacy, Parking, Parks; ids chip_restaurants, chip_coffee, chip_gas, chip_groceries, chip_things_to_do, chip_hotels, chip_bars, chip_pharmacy, chip_parking, chip_parks), hidden when Category shortcuts is Hidden; the layers button, round and white with a layers symbol, at the right under the chips (id layers_button, accessibility text Layers); the locate button, round and white with a my-location symbol in teal, at the bottom right (id locate_button, accessibility text Center on my location); a round compass (id compass) under the layers button only while the map's bearing is not 0, whose tap calls resetNorth; at the bottom left the scale bar (id scale_bar), a line with its label above (id scale_bar_label, e.g. 1000 ft or 300 m, in the units of the setting, from VelaMap.metersPerVp) and the credit © OpenStreetMap (id map_credit), always shown. A tap on the search bar opens Search; a chip calls SearchStore.setCategory and opens Results; a tap on a pin opens Place for SearchStore.place(pin id); a tap on a basemap place opens Place for SearchStore.fromMapFeature; a long press drops a pin (SearchStore.dropPin) and opens Place for it. The locate button asks for location (APPROXIMATELY_LOCATION and LOCATION) on its first tap, never at launch; granted, it shows the location dot and flies there at zoom 15; refused, the map stays usable. On appear the screen applies the settings to the map: setLook(mapLook, dark) where dark is SettingsStore.isDark of the system's colour mode, again whenever the look, the theme or the system's colour mode changes (a @Monitor on the settings), set3dBuildings, setRotateEnabled(!keepNorthUp); the camera opens at SettingsStore.lastCamera() (the first time the world: lat 20, lng 0, zoom 1.5), or where the user is when Where the map opens is Where I am and location was already granted. onCameraIdle saves the camera (SettingsStore.saveCamera), updates the compass and the scale bar.
// Keep the root id 'page_Map', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
// Back on this (home) screen leaves the app unless a handler consumes it: import { BackBridge } from '../common/BackBridge'
// and BackBridge.set(() => boolean) in aboutToAppear (return true when you left a mode, such as a selection; the kit's overlay parts close on Back by themselves), BackBridge.set(null) in aboutToDisappear.
// This screen is not inside a NavDestination, so it has no onShown. To reload when the user comes back from a pushed screen:
// import { HomeShown } from '../common/BackBridge', HomeShown.set(() => { this.reload(); }) in aboutToAppear, HomeShown.set(null) in aboutToDisappear.
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct MapPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    Stack({ alignContent: Alignment.BottomEnd }) {
      Column() {
        AppBar({ title: $r('app.string.title_Map'), showBack: false })
        // TODO(factory): implement Map
        Text('TODO(factory): implement Map')
      }
      .width('100%')
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppColors.background)
    .id('page_Map')
  }
}
