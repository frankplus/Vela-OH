// Entity "Route" from the AppSpec (persistence: memory). Generated shape; the data work item may extend it,
// keeping RouteData, toJSON and fromJSON in step with the fields.

/** Route as plain data: what goes to storage and comes back from it. */
export interface RouteData {
  id: string;
  mode: string;
  durationS: number;
  distanceM: number;
  via: string;
  lats: number[];
  lngs: number[];
}

@ObservedV2
export class Route {
  @Trace id: string = '';
  @Trace mode: string = '';
  @Trace durationS: number = 0;
  @Trace distanceM: number = 0;
  @Trace via: string = '';
  @Trace lats: number[] = [];
  @Trace lngs: number[] = [];

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): RouteData {
    return {
      id: this.id,
      mode: this.mode,
      durationS: this.durationS,
      distanceM: this.distanceM,
      via: this.via,
      lats: this.lats.slice(),
      lngs: this.lngs.slice(),
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as RouteData[]).map((d: RouteData) => Route.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: RouteData): Route {
    const item = new Route();
    if (d.id !== undefined) {
      item.id = d.id;
    }
    if (d.mode !== undefined) {
      item.mode = d.mode;
    }
    if (d.durationS !== undefined) {
      item.durationS = d.durationS;
    }
    if (d.distanceM !== undefined) {
      item.distanceM = d.distanceM;
    }
    if (d.via !== undefined) {
      item.via = d.via;
    }
    if (d.lats !== undefined) {
      item.lats = d.lats.slice();
    }
    if (d.lngs !== undefined) {
      item.lngs = d.lngs.slice();
    }
    return item;
  }
}
