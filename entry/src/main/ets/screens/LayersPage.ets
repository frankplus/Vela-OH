// Screen "Layers": A panel over the map (dialog-mode, transparent outside it), white with rounded top corners: the header Layers with a close button (id layers_close, accessibility text Close); Map type: five tiles in a row, each a rounded swatch of the look's land, road and water colours with its name under it (look_vela Vela, look_bright Bright, look_positron Positron, look_fiord Fiord, look_black Black), the chosen one ringed in teal; Map details: a tile 3D buildings (id buildings_3d_tile) ringed when on. A choice applies at once (VelaMap.setLook / set3dBuildings) and is kept (SettingsStore.setMapLook / setBuildings3d).
// Keep the root id 'page_Layers', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct LayersPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Layers'), onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Layers
          Text('TODO(factory): implement Layers')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Layers')
  }
}
