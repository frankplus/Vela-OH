// MapView: the map on screen. Put one on the home screen, full size, under everything else:
//
//   Stack() {
//     MapView()                // id 'map_view'
//     // the search bar, the buttons, the panels: over the map
//   }
//
// It shows VelaMap.shared(), and passes the gestures to it: a drag pans, two fingers pinch,
// turn and pan, a double tap zooms in, a tap reports what is under it (MapListener.onTap), a
// long press reports the point (MapListener.onLongPress). Everything else (the look, the camera,
// pins, routes) is done through VelaMap.
//
// The XComponent has the id 'map_view', so a test can find the map and capture its frames.

import { MapGestures } from './gestures';
import { MapController } from './MapController';
import { VelaMap } from './VelaMap';

// Reports the XComponent's surface to the engine. The surface's size is in physical pixels,
// and the map's is in virtual pixels.
class MapSurfaceController extends XComponentController {
  private readonly engine: MapController;
  private readonly context: UIContext;

  constructor(engine: MapController, context: UIContext) {
    super();
    this.engine = engine;
    this.context = context;
  }

  onSurfaceCreated(surfaceId: string): void {
    this.engine.surfaceAvailable(BigInt(surfaceId));
  }

  onSurfaceChanged(surfaceId: string, rect: SurfaceRect): void {
    this.engine.setSize({
      width: Math.max(1, Math.round(this.context.px2vp(rect.surfaceWidth))),
      height: Math.max(1, Math.round(this.context.px2vp(rect.surfaceHeight))),
    });
  }

  onSurfaceDestroyed(surfaceId: string): void {
    this.engine.surfaceLost(BigInt(surfaceId));
  }
}

@ComponentV2
export struct MapView {
  /** The accessibility text of the map. */
  @Param label: string = 'Map';

  private velaMap: VelaMap = VelaMap.shared();
  private surface: MapSurfaceController =
    new MapSurfaceController(this.velaMap.engineFor(this.getUIContext().vp2px(1)), this.getUIContext());
  private gestures: MapGestures = new MapGestures(() => this.velaMap.handle,
    () => this.velaMap.rotateEnabled, () => this.velaMap.markUserMove(),
    (kind: string) => this.velaMap.emitGesture(kind), () => this.velaMap.pitchNow());

  aboutToDisappear(): void {
    this.velaMap.releaseEngine();
  }

  build() {
    XComponent({ type: XComponentType.SURFACE, controller: this.surface })
      .id('map_view')
      .accessibilityText(this.label)
      .width('100%')
      .height('100%')
      .onTouch((event: TouchEvent) => this.gestures.onTouch(event))
      .gesture(GestureGroup(GestureMode.Parallel,
        // One of these per touch: a long press that was recognized is not also a tap.
        GestureGroup(GestureMode.Exclusive,
          TapGesture({ count: 2, distanceThreshold: 10 }).onAction((event: GestureEvent) => this.gestures.doubleTap(event)),
          LongPressGesture({ duration: 500 }).onAction((event: GestureEvent) => {
            const finger = event.fingerList[0];
            if (finger !== undefined && !event.repeat) {
              this.velaMap.handleLongPress(finger.localX, finger.localY);
            }
          }),
          TapGesture({ count: 1, distanceThreshold: 10 }).onAction((event: GestureEvent) => {
            const finger = event.fingerList[0];
            this.velaMap.handleTap(finger.localX, finger.localY);
          })),
        PanGesture()
          .onActionStart((event: GestureEvent) => this.gestures.panStart(event))
          .onActionUpdate((event: GestureEvent) => this.gestures.pan(event))
          .onActionEnd((event: GestureEvent) => this.gestures.panEnd(event))
          .onActionCancel(() => this.gestures.cancel()),
        PinchGesture()
          .onActionStart((event: GestureEvent) => this.gestures.pinchStart(event))
          .onActionUpdate((event: GestureEvent) => this.gestures.pinch(event)),
        RotationGesture()
          .onActionStart((event: GestureEvent) => this.gestures.rotateStart(event))
          .onActionUpdate((event: GestureEvent) => this.gestures.rotate(event))))
  }
}
