// Entity "Suggestion" from the AppSpec (persistence: memory). Generated shape; the data work item may extend it,
// keeping SuggestionData, toJSON and fromJSON in step with the fields.

/** Suggestion as plain data: what goes to storage and comes back from it. */
export interface SuggestionData {
  placeId: string;
  name: string;
  address: string;
  distanceM: number;
  source: string;
  fillText: string;
}

@ObservedV2
export class Suggestion {
  @Trace placeId: string = '';
  @Trace name: string = '';
  @Trace address: string = '';
  @Trace distanceM: number = -1;
  @Trace source: string = '';
  @Trace fillText: string = '';

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): SuggestionData {
    return {
      placeId: this.placeId,
      name: this.name,
      address: this.address,
      distanceM: this.distanceM,
      source: this.source,
      fillText: this.fillText,
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as SuggestionData[]).map((d: SuggestionData) => Suggestion.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: SuggestionData): Suggestion {
    const item = new Suggestion();
    if (d.placeId !== undefined) {
      item.placeId = d.placeId;
    }
    if (d.name !== undefined) {
      item.name = d.name;
    }
    if (d.address !== undefined) {
      item.address = d.address;
    }
    if (d.distanceM !== undefined) {
      item.distanceM = d.distanceM;
    }
    if (d.source !== undefined) {
      item.source = d.source;
    }
    if (d.fillText !== undefined) {
      item.fillText = d.fillText;
    }
    return item;
  }
}
