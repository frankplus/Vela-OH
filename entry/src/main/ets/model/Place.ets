// Entity "Place" from the AppSpec (persistence: memory). Generated shape; the data work item may extend it,
// keeping PlaceData, toJSON and fromJSON in step with the fields.

/** Place as plain data: what goes to storage and comes back from it. */
export interface PlaceData {
  id: string;
  name: string;
  category: string;
  lat: number;
  lng: number;
  address: string;
  phone: string;
  website: string;
  hours: string;
  source: string;
  osmValue: string;
}

@ObservedV2
export class Place {
  @Trace id: string = '';
  @Trace name: string = '';
  @Trace category: string = '';
  @Trace lat: number = 0;
  @Trace lng: number = 0;
  @Trace address: string = '';
  @Trace phone: string = '';
  @Trace website: string = '';
  @Trace hours: string = '';
  @Trace source: string = 'photon';
  @Trace osmValue: string = '';

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): PlaceData {
    return {
      id: this.id,
      name: this.name,
      category: this.category,
      lat: this.lat,
      lng: this.lng,
      address: this.address,
      phone: this.phone,
      website: this.website,
      hours: this.hours,
      source: this.source,
      osmValue: this.osmValue,
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as PlaceData[]).map((d: PlaceData) => Place.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: PlaceData): Place {
    const item = new Place();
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
    if (d.phone !== undefined) {
      item.phone = d.phone;
    }
    if (d.website !== undefined) {
      item.website = d.website;
    }
    if (d.hours !== undefined) {
      item.hours = d.hours;
    }
    if (d.source !== undefined) {
      item.source = d.source;
    }
    if (d.osmValue !== undefined) {
      item.osmValue = d.osmValue;
    }
    return item;
  }
}
