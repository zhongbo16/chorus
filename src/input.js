// Keyboard + mouse. Mouse look works with pointer lock, or by dragging if lock is unavailable.
export class Input {
  constructor(target) {
    this.keys = new Set();
    this.hit = new Set();
    this.mdx = 0; this.mdy = 0;
    this.locked = false; this.dragging = false;
    addEventListener('keydown', e => {
      if (['Space', 'Tab', 'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight'].includes(e.code)) e.preventDefault();
      if (!e.repeat) this.hit.add(e.code);
      this.keys.add(e.code);
    });
    addEventListener('keyup', e => this.keys.delete(e.code));
    addEventListener('blur', () => this.keys.clear());
    addEventListener('mousemove', e => {
      if (this.locked || this.dragging) { this.mdx += e.movementX; this.mdy += e.movementY; }
    });
    target.addEventListener('mousedown', () => { if (!this.locked) this.dragging = true; });
    addEventListener('mouseup', () => { this.dragging = false; });
    document.addEventListener('pointerlockchange', () => { this.locked = document.pointerLockElement === target; });
  }
  down(c) { return this.keys.has(c); }
  pressed(c) { return this.hit.has(c); }
  endFrame() { this.hit.clear(); this.mdx = 0; this.mdy = 0; }
}
