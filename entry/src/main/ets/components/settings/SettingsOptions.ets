import { SettingsStore } from '../../model/SettingsStore';

export class SettingsOpt {
  value: string;
  label: Resource;

  constructor(value: string, label: Resource) {
    this.value = value;
    this.label = label;
  }
}

export class SettingsOptions {
  static themeTitle(): Resource {
    return $r('app.string.settings_theme');
  }

  static optionsFor(kind: string): SettingsOpt[] {
    const store = SettingsStore.getInstance();
    const out: SettingsOpt[] = [];
    if (kind === 'theme') {
      for (const v of ['system', 'light', 'dark']) {
        out.push(new SettingsOpt(v, store.themeName(v)));
      }
    } else if (kind === 'units') {
      out.push(new SettingsOpt('imperial', $r('app.string.settings_units_imperial')));
      out.push(new SettingsOpt('metric', $r('app.string.settings_units_metric')));
    } else if (kind === 'look') {
      for (const v of ['vela', 'bright', 'positron', 'fiord', 'black']) {
        out.push(new SettingsOpt(v, store.lookName(v)));
      }
    } else if (kind === 'start') {
      for (const v of ['here', 'last']) {
        out.push(new SettingsOpt(v, store.startViewName(v)));
      }
    } else if (kind === 'chips') {
      for (const v of ['row', 'hidden']) {
        out.push(new SettingsOpt(v, store.chipsName(v)));
      }
    } else if (kind === 'demospeed') {
      out.push(new SettingsOpt('1', $r('app.string.settings_demo_speed_1')));
      out.push(new SettingsOpt('4', $r('app.string.settings_demo_speed_4')));
      out.push(new SettingsOpt('10', $r('app.string.settings_demo_speed_10')));
    }
    return out;
  }

  static titleFor(kind: string): Resource {
    if (kind === 'theme') {
      return $r('app.string.settings_theme');
    } else if (kind === 'units') {
      return $r('app.string.settings_units');
    } else if (kind === 'look') {
      return $r('app.string.settings_map_look');
    } else if (kind === 'start') {
      return $r('app.string.settings_start_view');
    } else if (kind === 'demospeed') {
      return $r('app.string.settings_demo_speed');
    }
    return $r('app.string.settings_category_chips');
  }

  static currentFor(kind: string): string {
    const store = SettingsStore.getInstance();
    const s = store.get();
    if (kind === 'theme') {
      return s.theme;
    } else if (kind === 'units') {
      return store.useImperial() ? 'imperial' : 'metric';
    } else if (kind === 'look') {
      return s.mapLook;
    } else if (kind === 'start') {
      return s.startView;
    } else if (kind === 'demospeed') {
      return `${s.demoSpeed}`;
    }
    return s.categoryChips;
  }

  static async apply(kind: string, value: string): Promise<void> {
    const store = SettingsStore.getInstance();
    if (kind === 'theme') {
      await store.setTheme(value);
    } else if (kind === 'units') {
      await store.setUnits(value);
    } else if (kind === 'look') {
      await store.setMapLook(value);
    } else if (kind === 'start') {
      await store.setStartView(value);
    } else if (kind === 'demospeed') {
      await store.setDemoSpeed(parseInt(value));
    } else {
      await store.setCategoryChips(value);
    }
  }
}
