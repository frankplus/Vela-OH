// The types a screen exchanges with VelaMap.

export interface GeoPoint {
  lat: number;
  lng: number;
}

/** What a pin stands for; it decides the pin's color. */
export type PinKind = 'result' | 'place' | 'start' | 'stop' | 'saved' | 'dropped';

export interface MapPin {
  /** Unique among the pins shown; a tap on the pin reports it. */
  id: string;
  lat: number;
  lng: number;
  /** The label under the pin; empty for none. */
  title: string;
  kind: PinKind;
  /** Drawn larger, its label always shown. */
  selected: boolean;
}

export interface RouteLine {
  id: string;
  /** The line, in order, at least two points. */
  points: GeoPoint[];
  /** The route in use is blue and on top; the others are grey alternates. */
  selected: boolean;
}

/** Something drawn on the map under a tap: a place of the basemap, or one of the pins. */
export interface MapFeature {
  /** 'pin' for one of setPins' pins, 'basemap' for a place the map draws. */
  source: string;
  /** The pin's id; the basemap feature's id (OpenStreetMap), or '' when it has none. */
  id: string;
  name: string;
  /** The basemap's class and subclass of the place ("cafe", "shop"), '' for a pin. */
  category: string;
  lat: number;
  lng: number;
}

export interface MapTap {
  lat: number;
  lng: number;
  /** The point on the MapView, in vp. */
  x: number;
  y: number;
  /** What was drawn there, or null; always null for a long press. */
  feature: MapFeature | null;
}

export interface CameraState {
  lat: number;
  lng: number;
  zoom: number;
  /** Degrees clockwise from north: 0 when north is up. */
  bearing: number;
  /** Degrees of tilt: 0 when flat. */
  pitch: number;
}

export interface Insets {
  top: number;
  bottom: number;
  left: number;
  right: number;
}

/** A point on the MapView, vp. */
export interface ScreenPoint {
  x: number;
  y: number;
}

/** Where the follow camera goes: center, zoom, bearing and pitch in degrees, padding in vp. */
export interface CameraTarget {
  center: GeoPoint;
  zoom: number;
  bearing: number;
  pitch: number;
  padding: Insets;
}

/** What a screen hears from the map. Every member is optional. */
export interface MapListener {
  /** The camera moved: at most once a frame during gestures and animations. */
  onCameraChanged?: (camera: CameraState) => void;
  /** A gesture began: 'pan', 'pinch', 'rotate', 'tilt' or 'doubleTap'. */
  onUserGesture?: (kind: string) => void;
  /** A single tap on the map. */
  onTap?: (tap: MapTap) => void;
  /** A long press: Vela drops a pin there. */
  onLongPress?: (tap: MapTap) => void;
  /** The camera came to rest after moving (a gesture, an animation or a command). */
  onCameraIdle?: (camera: CameraState) => void;
  /** The user's gesture began moving the camera (not a move asked for by code); once per move. */
  onCameraMoveByUser?: () => void;
}
