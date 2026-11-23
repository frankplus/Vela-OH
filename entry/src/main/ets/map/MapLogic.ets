// Plain logic of the map engine, apart from the components so that tests can reach it.

/** An angle in degrees, wrapped to [-180, 180). */
export function wrapDegrees(degrees: number): number {
  return (((degrees + 180) % 360) + 360) % 360 - 180;
}

/** The bearing change a rotation gesture applies: the content turns with the fingers, so the bearing goes the other way; none when rotation is off. */
export function rotationTurn(enabled: boolean, angle: number, lastAngle: number): number {
  return enabled ? -wrapDegrees(angle - lastAngle) : 0;
}

/**
 * Tells a camera move caused by the user's gesture from one asked for by code: the first
 * gesture event after the camera was at rest is reported once; the next idle clears it.
 */
export class UserMoveTracker {
  private moving = false;

  /** Returns true when this event starts a user move (the listeners are told then). */
  mark(): boolean {
    if (this.moving) {
      return false;
    }
    this.moving = true;
    return true;
  }

  /** The camera came to rest; returns whether the move that ended was the user's. */
  idle(): boolean {
    const was = this.moving;
    this.moving = false;
    return was;
  }

  get byUser(): boolean {
    return this.moving;
  }
}
