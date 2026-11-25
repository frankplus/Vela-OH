// The maneuver symbols by OSRM type and modifier: the same mapping as the Steps screen.
import { Icons } from '../../kit/Kit';

export class ManeuverGlyph {
  symbol: Resource;
  angle: number;

  constructor(symbol: Resource, angle: number) {
    this.symbol = symbol;
    this.angle = angle;
  }
}

/** The arrow's glyph and its rotation in degrees (clockwise): back points left, forward points right. */
export function maneuverGlyph(type: string, modifier: string, isDepart: boolean): ManeuverGlyph {
  const t = type.toLowerCase();
  const m = modifier.toLowerCase();
  if (isDepart || t === 'depart' || t.indexOf('start') >= 0) {
    return new ManeuverGlyph(Icons.forward, -90);
  }
  if (t === 'arrive' || t.indexOf('destination') >= 0) {
    return new ManeuverGlyph(Icons.flagFilled, 0);
  }
  if (t.indexOf('roundabout') >= 0 || t.indexOf('rotary') >= 0) {
    return new ManeuverGlyph(Icons.refresh, 0);
  }
  if (m === 'uturn' || t.indexOf('uturn') >= 0) {
    return new ManeuverGlyph(Icons.undo, 0);
  }
  if (m === 'slight left') {
    return new ManeuverGlyph(Icons.back, 45);
  }
  if (m === 'slight right') {
    return new ManeuverGlyph(Icons.forward, -45);
  }
  if (m === 'sharp left') {
    return new ManeuverGlyph(Icons.back, -45);
  }
  if (m === 'sharp right') {
    return new ManeuverGlyph(Icons.forward, 45);
  }
  if (m === 'left') {
    return new ManeuverGlyph(Icons.back, 0);
  }
  if (m === 'right') {
    return new ManeuverGlyph(Icons.forward, 0);
  }
  return new ManeuverGlyph(Icons.forward, -90);
}
