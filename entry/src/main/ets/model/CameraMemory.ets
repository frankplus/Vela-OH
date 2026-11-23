// Entity "CameraMemory" from the AppSpec (persistence: preferences). Generated shape; the data work item may extend it,
// keeping CameraMemoryData, toJSON and fromJSON in step with the fields.

/** CameraMemory as plain data: what goes to storage and comes back from it. */
export interface CameraMemoryData {
  lat: number;
  lng: number;
  zoom: number;
  saved: boolean;
}

@ObservedV2
export class CameraMemory {
  @Trace lat: number = 20;
  @Trace lng: number = 0;
  @Trace zoom: number = 1.5;
  @Trace saved: boolean = false;

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): CameraMemoryData {
    return {
      lat: this.lat,
      lng: this.lng,
      zoom: this.zoom,
      saved: this.saved,
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as CameraMemoryData[]).map((d: CameraMemoryData) => CameraMemory.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: CameraMemoryData): CameraMemory {
    const item = new CameraMemory();
    if (d.lat !== undefined) {
      item.lat = d.lat;
    }
    if (d.lng !== undefined) {
      item.lng = d.lng;
    }
    if (d.zoom !== undefined) {
      item.zoom = d.zoom;
    }
    if (d.saved !== undefined) {
      item.saved = d.saved;
    }
    return item;
  }
}
