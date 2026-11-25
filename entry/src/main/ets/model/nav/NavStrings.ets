// Vela's EnNavStrings: the instruction words of a maneuver, the Then rule and the road abbreviations.
// The words are string resources read by name (string_nav.json), so the test HAP finds them too.
import { Res } from '../Support';

/** The Then tab shows when the next maneuver lies within this many metres of the current one. */
export const THEN_MAX_M = 500;

export function thenShown(gapM: number): boolean {
  return gapM <= THEN_MAX_M;
}

export function enOrdinal(n: number): string {
  const m100 = n % 100;
  if (m100 >= 11 && m100 <= 13) {
    return `${n}th`;
  }
  const m10 = n % 10;
  if (m10 === 1) {
    return `${n}st`;
  }
  if (m10 === 2) {
    return `${n}nd`;
  }
  if (m10 === 3) {
    return `${n}rd`;
  }
  return `${n}th`;
}

/**
 * The words of a maneuver. type and modifier are the router's (OSRM maneuver type and modifier); road, dest and exitNo
 * are data and may be empty; rbExit is the roundabout exit number, 0 when unknown.
 */
export function phrase(type: string, modifier: string, road: string, dest: string = '', exitNo: string = '', rbExit: number = 0): string {
  const m = modifier.trim();
  const onto = road !== '' ? ` ${Res.get('nav_w_onto')} ${road}` : '';
  let toward = '';
  if (dest !== '') {
    toward = ` ${Res.get('nav_w_toward')} ${dest}`;
  } else if (road !== '') {
    toward = onto;
  }
  const w = (name: string): string => Res.get(name);
  const withM = (name: string): string => `${w(name)} ${m}`.trim();
  switch (type) {
    case 'depart':
      return road !== '' ? `${w('nav_w_depart')} ${road}` : w('nav_w_start');
    case 'arrive':
      return w('nav_w_arrive');
    case 'turn':
    case 'end of road':
      return withM('nav_w_turn') + onto;
    case 'continue':
    case 'new name':
      return m !== '' && m !== 'straight' ? withM('nav_w_bear') + onto : w('nav_w_continue') + onto;
    case 'merge':
      return w('nav_w_merge') + toward;
    case 'on ramp':
    case 'ramp':
      if (m.indexOf('right') >= 0) {
        return w('nav_w_ramp_right') + toward;
      }
      if (m.indexOf('left') >= 0) {
        return w('nav_w_ramp_left') + toward;
      }
      return w('nav_w_ramp') + toward;
    case 'off ramp':
      return exitNo !== '' ? `${w('nav_w_exit_no')} ${exitNo}${toward}` : w('nav_w_exit') + toward;
    case 'fork':
      return withM('nav_w_keep') + toward;
    case 'roundabout':
    case 'rotary':
    case 'exit roundabout':
    case 'exit rotary':
      if (rbExit <= 0) {
        return w('nav_w_rb_enter') + onto;
      }
      if (m === 'straight') {
        return `${w('nav_w_rb_straight')}${onto}, ${Res.get('nav_w_rb_exit', enOrdinal(rbExit))}`;
      }
      return `${Res.get('nav_w_rb_take', enOrdinal(rbExit))}${onto}`;
    case 'roundabout turn':
      return withM('nav_w_rb_turn') + onto;
    case 'uturn':
      return w('nav_w_uturn') + onto;
    default:
      return m !== '' ? withM('nav_w_turn') + onto : w('nav_w_continue') + onto;
  }
}

const ABBREVIATIONS: string[][] = [
  ['Boulevard', 'Blvd'], ['Street', 'St'], ['Avenue', 'Ave'], ['Road', 'Rd'], ['Drive', 'Dr'], ['Lane', 'Ln'],
  ['Court', 'Ct'], ['Highway', 'Hwy'], ['Parkway', 'Pkwy'], ['Place', 'Pl'], ['Terrace', 'Ter'], ['Circle', 'Cir'],
  ['Freeway', 'Fwy'], ['Expressway', 'Expy'], ['Square', 'Sq'], ['Trail', 'Trl'], ['Way', 'Way'],
  ['North', 'N'], ['South', 'S'], ['East', 'E'], ['West', 'W'],
];

/** Richards Boulevard gives Richards Blvd; a leading direction word stays whole (East 7th Street gives East 7th St). */
export function abbreviateRoad(road: string): string {
  const parts = road.trim().split(/\s+/);
  const out: string[] = [];
  for (let i = 0; i < parts.length; i++) {
    let word = parts[i];
    for (let k = 0; k < ABBREVIATIONS.length; k++) {
      if (word === ABBREVIATIONS[k][0] && !(k >= 17 && i === 0)) {
        word = ABBREVIATIONS[k][1];
        break;
      }
    }
    out.push(word);
  }
  return out.join(' ');
}

/** The road an instruction names (after onto or on), '' when it names none. */
export function roadOfInstruction(instruction: string): string {
  const onto = instruction.lastIndexOf(' onto ');
  if (onto >= 0) {
    return instruction.substring(onto + 6).trim();
  }
  const head = `${Res.get('nav_w_depart')} `;
  if (instruction.indexOf(head) === 0) {
    return instruction.substring(head.length).trim();
  }
  const cont = `${Res.get('nav_w_continue')} `;
  if (instruction.indexOf(cont) === 0) {
    return instruction.substring(cont.length).trim();
  }
  return '';
}
