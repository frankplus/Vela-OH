// Entity "RouteStep" from the AppSpec (persistence: memory). Generated shape; the data work item may extend it,
// keeping RouteStepData, toJSON and fromJSON in step with the fields.

/** RouteStep as plain data: what goes to storage and comes back from it. */
export interface RouteStepData {
  index: number;
  instruction: string;
  maneuverType: string;
  modifier: string;
  distanceM: number;
  lat: number;
  lng: number;
}

@ObservedV2
export class RouteStep {
  @Trace index: number = 0;
  @Trace instruction: string = '';
  @Trace maneuverType: string = '';
  @Trace modifier: string = '';
  @Trace distanceM: number = 0;
  @Trace lat: number = 0;
  @Trace lng: number = 0;

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): RouteStepData {
    return {
      index: this.index,
      instruction: this.instruction,
      maneuverType: this.maneuverType,
      modifier: this.modifier,
      distanceM: this.distanceM,
      lat: this.lat,
      lng: this.lng,
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as RouteStepData[]).map((d: RouteStepData) => RouteStep.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: RouteStepData): RouteStep {
    const item = new RouteStep();
    if (d.index !== undefined) {
      item.index = d.index;
    }
    if (d.instruction !== undefined) {
      item.instruction = d.instruction;
    }
    if (d.maneuverType !== undefined) {
      item.maneuverType = d.maneuverType;
    }
    if (d.modifier !== undefined) {
      item.modifier = d.modifier;
    }
    if (d.distanceM !== undefined) {
      item.distanceM = d.distanceM;
    }
    if (d.lat !== undefined) {
      item.lat = d.lat;
    }
    if (d.lng !== undefined) {
      item.lng = d.lng;
    }
    return item;
  }
}
