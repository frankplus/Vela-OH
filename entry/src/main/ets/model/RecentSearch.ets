// Entity "RecentSearch" from the AppSpec (persistence: preferences). Generated shape; the data work item may extend it,
// keeping RecentSearchData, toJSON and fromJSON in step with the fields.

/** RecentSearch as plain data: what goes to storage and comes back from it. */
export interface RecentSearchData {
  text: string;
  at: number;
}

@ObservedV2
export class RecentSearch {
  @Trace text: string = '';
  @Trace at: number = 0;

  /**
   * JSON.stringify calls this, for one entity or a list of them. Without it the fields are written under internal
   * names (__ob_<field>) and nothing reads back.
   */
  toJSON(): RecentSearchData {
    return {
      text: this.text,
      at: this.at,
    };
  }

  /** An entity from data read back: (JSON.parse(raw) as RecentSearchData[]).map((d: RecentSearchData) => RecentSearch.fromJSON(d)). A field the data lacks keeps its initial value. */
  static fromJSON(d: RecentSearchData): RecentSearch {
    const item = new RecentSearch();
    if (d.text !== undefined) {
      item.text = d.text;
    }
    if (d.at !== undefined) {
      item.at = d.at;
    }
    return item;
  }
}
