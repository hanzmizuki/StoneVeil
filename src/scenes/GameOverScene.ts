import Phaser from 'phaser';
import { GameState } from '../systems/GameState';

export class GameOverScene extends Phaser.Scene {
  constructor() { super('GameOver'); }
  create(data: { reason?: string }): void {
    this.add.text(640, 260, 'GAME OVER', { fontFamily: 'monospace', fontSize: '72px', color: '#ff5555' }).setOrigin(0.5);
    this.add.text(640, 340, data.reason ?? 'You could not pay the tax.', { fontFamily: 'monospace', fontSize: '24px', color: '#ffffff' }).setOrigin(0.5);
    const t = this.add.text(640, 460, 'Try Again', { fontFamily: 'monospace', fontSize: '30px', backgroundColor: '#12306a', padding: { x: 18, y: 8 } })
      .setOrigin(0.5).setInteractive({ useHandCursor: true });
    t.on('pointerdown', () => { GameState.reset(); this.scene.start('Title'); });
  }
}
