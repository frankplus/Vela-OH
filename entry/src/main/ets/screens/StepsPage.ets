// Screen "Steps": A panel over the map (dialog-mode, transparent outside it), the upper part of the screen left for the map: the header Steps with a close button (id steps_close, accessibility text Close steps); the selected route's time and distance (id steps_summary, e.g. 17 min · 10.2 km); then every step as a row (step_row_<i>): a turn symbol by its maneuver (the platform's symbols: straight, left, right, slight, sharp, U-turn, roundabout, ramp, arrive), the instruction as Vela words it (step_text_<i>, e.g. Head out on The Embarcadero, Turn left onto C Street, Take the exit toward …, Arrive at your destination) and its distance in the setting's units (step_distance_<i>). A tap on a step flies the map to its point at zoom 17; the route stays drawn.
// Keep the root id 'page_Steps', the pathStack consumer and this frame (Stack > Column > AppBar, then
// the content): the factory's walker and the navigation host rely on them. A floating button and the kit's
// overlay parts (ConfirmDialog, ContentDialog, BottomSheet, NavDrawer) go last in the Stack.
// Push other screens with this.pathStack.pushPathByName(<name>, <string param>).
import { AppColors } from '../theme/Theme';
import { AppBar } from '../kit/Kit';

@ComponentV2
export struct StepsPage {
  @Consumer('pathStack') pathStack: NavPathStack = new NavPathStack();

  build() {
    NavDestination() {
      Stack({ alignContent: Alignment.BottomEnd }) {
        Column() {
          AppBar({ title: $r('app.string.title_Steps'), onBack: () => { this.pathStack.pop(); } })
          // TODO(factory): implement Steps
          Text('TODO(factory): implement Steps')
        }
        .width('100%')
        .height('100%')
      }
      .width('100%')
      .height('100%')
      .backgroundColor(AppColors.background)
    }
    .hideTitleBar(true)
    .id('page_Steps')
  }
}
