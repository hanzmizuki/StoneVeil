import Phaser from 'phaser';

// Generates geometric placeholder textures. Swap for real sprites later.
export class BootScene extends Phaser.Scene {
  constructor() { super('Boot'); }
  create(): void {
    const g = this.make.graphics({ x: 0, y: 0 }, false);
    // Player placeholder: 22x34 barbarian block
    g.fillStyle(0xc97b4a).fillRect(0, 0, 22, 34);
    g.fillStyle(0x5a3320).fillRect(0, 0, 22, 10);
    g.fillStyle(0xffffff).fillRect(14, 12, 3, 3);
    g.generateTexture('player', 22, 34); g.clear();
    // Floor / wall tiles 32x32
    g.fillStyle(0x6fb8e8).fillRect(0, 0, 32, 32);
    g.fillStyle(0x9fd8ff).fillRect(5, 7, 2, 2).fillRect(20, 18, 2, 2).fillRect(12, 26, 2, 2);
    g.generateTexture('floor1', 32, 32); g.clear();
    g.fillStyle(0x0b1230).fillRect(0, 0, 32, 32);
    g.fillStyle(0x121c4a).fillRect(0, 0, 32, 3);
    g.generateTexture('wall1', 32, 32); g.clear();
    // Particle dot
    g.fillStyle(0xffffff).fillCircle(4, 4, 4);
    g.generateTexture('dot', 8, 8); g.clear();
    g.destroy();
    this.scene.start('Title');
  }
}
