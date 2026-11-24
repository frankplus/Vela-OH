// The action pills: Directions, and Call and Website when the place has them.
import { Space } from '../../theme/Theme';
import { PrimaryButton, SecondaryButton } from '../../kit/Kit';

@ComponentV2
export struct PlaceActions {
  @Param hasPhone: boolean = false;
  @Param hasWebsite: boolean = false;
  @Event onDirections: () => void = () => {};
  @Event onCall: () => void = () => {};
  @Event onWebsite: () => void = () => {};

  build() {
    Row({ space: Space.s }) {
      PrimaryButton({
        label: $r('app.string.place_directions'),
        eid: 'place_directions',
        fill: false,
        onTap: () => { this.onDirections(); }
      })
      if (this.hasPhone) {
        SecondaryButton({
          label: $r('app.string.place_call'),
          eid: 'place_call',
          fill: false,
          onTap: () => { this.onCall(); }
        })
      }
      if (this.hasWebsite) {
        SecondaryButton({
          label: $r('app.string.place_website'),
          eid: 'place_website',
          fill: false,
          onTap: () => { this.onWebsite(); }
        })
      }
    }
    .width('100%')
    .margin({ top: Space.m, bottom: Space.s })
  }
}
