// Screen "About": A page with the kit's app bar (back arrow, title About): the app icon, Vela Maps (id about_title), the version Version 1.0.0 (id about_version), A port of Vela Maps to OpenHarmony (id about_port), the licence line Licensed under the GNU General Public License v3.0 (GPL-3.0) (id about_licence), then the section Credits with one row each: OpenStreetMap contributors (id credit_osm), OpenFreeMap (id credit_openfreemap), MapLibre (id credit_maplibre), Photon by Komoot (id credit_photon), Nominatim (id credit_nominatim), FOSSGIS routing servers (OSRM, Valhalla) (id credit_fossgis), and github.com/PimpinPumpkin/Vela (id credit_repo).
// Keep the root id 'page_About', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct AboutPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_About'), onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement About
          Text('TODO(factory): implement About')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_About')
  }
}
