// Entity "SavedPlace" from the AppSpec (persistence: preferences). Generated shape; the data work item may extend it,
// keeping SavedPlaceData, toJSON and fromJSON in step with the fields.

/** SavedPlace as plain data: what goes to storage and comes back from it. */
export interface SavedPlaceData {
  id: string;
  name: string;
  category: string;
  lat: number;
  lng: number;
  address: string;
  savedAt: number;
}

@ObservedV2
export class SavedPlace {
  @Trace id: string = '';
  @Trace name: string = '';
  @Trace category: string = '';
  @Trace lat: number = 0;
  @Trace lng: number = 0;
  @Trace address: string = '';
  @Trace savedAt: number = 0;

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): SavedPlaceData {
    return {
      id: this.id,
      name: this.name,
      category: this.category,
      lat: this.lat,
      lng: this.lng,
      address: this.address,
      savedAt: this.savedAt,
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as SavedPlaceData[]).map((d: SavedPlaceData) => SavedPlace.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: SavedPlaceData): SavedPlace {
    const item = new SavedPlace();
    if (d.id !== undefined) {
      item.id = d.id;
    }
    if (d.name !== undefined) {
      item.name = d.name;
    }
    if (d.category !== undefined) {
      item.category = d.category;
    }
    if (d.lat !== undefined) {
      item.lat = d.lat;
    }
    if (d.lng !== undefined) {
      item.lng = d.lng;
    }
    if (d.address !== undefined) {
      item.address = d.address;
    }
    if (d.savedAt !== undefined) {
      item.savedAt = d.savedAt;
    }
    return item;
  }
}
