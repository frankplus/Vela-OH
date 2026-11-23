// The map engine: one MapLibre map rendering continuously into an XComponent's surface.
//
// From the ArkUI example of maplibre-native-ffi v0.202611.0 (examples/arkui, BSD-2-Clause,
// Copyright MapLibre contributors), with hooks for the events VelaMap needs. The component
// reports its surface when the platform creates one, and the controller attaches a session to
// it, or gives an attached session the new surface. The runtime, the map and the session live
// as long as the controller; a lost surface keeps the session and its tiles for the next one.
//
// Screens do not use this file: they use VelaMap.

import {
  FramePacerHandle,
  LogicalSize,
  MapHandle,
  MapMode,
  ohosFramePacerCreate,
  RenderDriverKind,
  RenderResult,
  RenderSessionHandle,
  RuntimeEvent,
  RuntimeEventFlag,
  RuntimeEventType,
  RuntimeHandle,
} from '@maplibre/native-ffi';

/** What the engine tells its owner. */
export interface EngineHooks {
  /** The map exists and takes commands (a style, the camera). Called once. */
  onReady: (map: MapHandle) => void;
  /** A style finished loading: sources and layers added to the last one are gone. */
  onStyleLoaded: () => void;
  /** The camera moved: a gesture, an animation or a command. Many times a second during a gesture. */
  onCameraChanged: () => void;
  /** Something failed: the library, a style, a frame. */
  onError: (message: string) => void;
}

export class MapController {
  private readonly hooks: EngineHooks;
  private readonly scaleFactor: number;
  private disposed = false;

  private runtime: RuntimeHandle | undefined = undefined;
  private map: MapHandle | undefined = undefined;
  private pacer: FramePacerHandle | undefined = undefined;
  private session: RenderSessionHandle | undefined = undefined;

  // The component's latest size, its latest surface, and the surface that the
  // session renders to. A surface ID is the one the component reports.
  private size: LogicalSize | undefined = undefined;
  private surface: bigint | undefined = undefined;
  private target: bigint | undefined = undefined;
  // Target changes run one at a time, in the order the component reports them.
  private targets: Promise<void> = Promise.resolve();

  constructor(scaleFactor: number, hooks: EngineHooks) {
    this.scaleFactor = scaleFactor;
    this.hooks = hooks;
  }

  get currentMap(): MapHandle | undefined {
    return this.map;
  }

  get currentSession(): RenderSessionHandle | undefined {
    return this.session;
  }

  get currentSize(): LogicalSize | undefined {
    return this.size;
  }

  start(): void {
    this.startMap().catch((error: Error) => this.fail(error));
  }

  dispose(): void {
    this.disposed = true;
    const session = this.session;
    const pacer = this.pacer;
    const map = this.map;
    const runtime = this.runtime;
    this.session = undefined;
    this.pacer = undefined;
    this.map = undefined;
    this.runtime = undefined;
    this.target = undefined;
    // After any target change in flight, release the session, and only then
    // the objects it used.
    this.targets = this.targets.then(async () => {
      await session?.release();
      pacer?.release();
      map?.dispose();
      runtime?.dispose();
    }).catch((error: Error) => console.error(`MapLibre: ${error.message}`));
  }

  setSize(size: LogicalSize): void {
    this.size = size;
    if (this.session !== undefined && this.target !== undefined) {
      this.session.discarding.resize(size);
    } else {
      this.retarget();
    }
  }

  surfaceAvailable(surface: bigint): void {
    this.surface = surface;
    this.retarget();
  }

  // The platform is destroying the surface. Release it from the session, and
  // keep the session and its tiles for the next surface.
  surfaceLost(surface: bigint): void {
    if (this.surface === surface) {
      this.surface = undefined;
    }
    this.enqueue(async () => {
      if (this.target === surface) {
        this.target = undefined;
        await this.session?.releaseTarget();
      }
    });
  }

  private async startMap(): Promise<void> {
    const runtime = await RuntimeHandle.create();
    if (this.disposed) {
      runtime.dispose();
      return;
    }
    this.runtime = runtime;

    const map = runtime.createMap({
      initialExtent: {
        width: this.size?.width ?? 1,
        height: this.size?.height ?? 1,
        scaleFactor: this.scaleFactor,
      },
      mapMode: MapMode.continuous,
      eventMask: RuntimeEventFlag.mapStyleLoaded |
        RuntimeEventFlag.mapLoadingFailed |
        RuntimeEventFlag.mapRenderError |
        RuntimeEventFlag.mapCameraDidChange,
    });
    this.map = map;
    runtime.discarding.setEventHandler({
      callback: (events: readonly RuntimeEvent[]) => {
        let moved = false;
        for (const event of events) {
          if (event.source !== map.id) {
            continue;
          }
          if (event.type === RuntimeEventType.mapStyleLoaded) {
            this.hooks.onStyleLoaded();
          } else if (event.type === RuntimeEventType.mapCameraDidChange) {
            moved = true;
          } else if (event.type === RuntimeEventType.mapLoadingFailed ||
            event.type === RuntimeEventType.mapRenderError) {
            this.hooks.onError(event.message);
          }
        }
        if (moved) {
          this.hooks.onCameraChanged();
        }
      },
    });
    // The pacer demands each frame at the display's next refresh after the map
    // changes, so the session needs no redraw wake.
    this.pacer = ohosFramePacerCreate();
    await map.ready;
    if (this.disposed) {
      return;
    }
    this.hooks.onReady(map);
    this.retarget();
  }

  // Gives the session the component's latest surface, attaching the session
  // first if there is none.
  private retarget(): void {
    this.enqueue(async () => {
      // The component can report its surface before the map is ready to take
      // a session.
      await this.map?.ready;
      const map = this.map;
      const size = this.size;
      const surface = this.surface;
      if (map === undefined || size === undefined || surface === undefined ||
        surface === this.target) {
        return;
      }
      this.target = surface;
      if (this.session === undefined) {
        // The session renders on a library thread, in a graphics context that
        // the library makes for the window.
        const session = map.attachOhosSurface({ logicalSize: size, surfaceId: surface }, undefined, {
          driver: RenderDriverKind.coreWorker,
          frameWake: { callback: () => this.drainFrameResults() },
        });
        this.session = session;
        session.setFramePacer(this.pacer);
        await session.ready;
      } else {
        await this.session.setOhosSurfaceTarget({ logicalSize: size, surfaceId: surface });
      }
    });
  }

  private enqueue(change: () => Promise<void>): void {
    this.targets = this.targets
      .then(() => this.disposed ? undefined : change())
      .catch((error: Error) => this.fail(error));
  }

  // The pacer demands the frames, and the frame wake reports how they went.
  private drainFrameResults(): void {
    const session = this.session;
    if (session === undefined) {
      return;
    }
    const results = session.drainFrameResults();
    if (results.some((result) => result.disposition === RenderResult.failed)) {
      this.fail(new Error(`The map failed to render a frame: ${session.getFailure()}`));
    }
  }

  private fail(error: Error): void {
    console.error(`MapLibre: ${error.message}`);
    if (!this.disposed) {
      this.hooks.onError(error.message);
    }
  }
}
