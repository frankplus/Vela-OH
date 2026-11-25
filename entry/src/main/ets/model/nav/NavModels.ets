// Observed state of a drive (what the Navigation screen shows) and the events the session raises. No ArkUI components.

export type NavPhase = 'driving' | 'rerouting' | 'arrived';

@ObservedV2
export class NavState {
  @Trace active: boolean = false;
  @Trace demo: boolean = false;
  @Trace mode: string = 'drive';
  @Trace phase: string = 'driving';
  @Trace stepIndex: number = 0;
  @Trace stepCount: number = 0;

  @Trace maneuverType: string = '';
  @Trace maneuverModifier: string = '';
  @Trace instruction: string = '';
  @Trace distanceToManeuverM: number = 0;

  @Trace thenShown: boolean = false;
  @Trace thenType: string = '';
  @Trace thenModifier: string = '';
  @Trace thenInstruction: string = '';

  @Trace remainingM: number = 0;
  @Trace remainingS: number = 0;
  @Trace etaMs: number = 0;
  @Trace roadName: string = '';

  @Trace speedMps: number = 0;
  @Trace lat: number = 0;
  @Trace lng: number = 0;
  @Trace headingDeg: number = 0;
  @Trace travelledM: number = 0;

  @Trace tripS: number = 0;
  @Trace tripM: number = 0;
  @Trace destName: string = '';
  @Trace destAddress: string = '';

  /** Back to the values of a drive not begun. */
  reset(): void {
    this.active = false;
    this.demo = false;
    this.mode = 'drive';
    this.phase = 'driving';
    this.stepIndex = 0;
    this.stepCount = 0;
    this.maneuverType = '';
    this.maneuverModifier = '';
    this.instruction = '';
    this.distanceToManeuverM = 0;
    this.thenShown = false;
    this.thenType = '';
    this.thenModifier = '';
    this.thenInstruction = '';
    this.remainingM = 0;
    this.remainingS = 0;
    this.etaMs = 0;
    this.roadName = '';
    this.speedMps = 0;
    this.lat = 0;
    this.lng = 0;
    this.headingDeg = 0;
    this.travelledM = 0;
    this.tripS = 0;
    this.tripM = 0;
    this.destName = '';
    this.destAddress = '';
  }
}

/** What the session tells the controller: step, offroute, reroute (new route adopted), alert, arrived. */
export class NavEvent {
  kind: string;
  /** alert: near or now. */
  band: string = '';
  /** alert: left, right or straight. */
  side: string = '';
  /** step: the new step index; reroute: the new step count. */
  index: number = 0;

  constructor(kind: string) {
    this.kind = kind;
  }
}
