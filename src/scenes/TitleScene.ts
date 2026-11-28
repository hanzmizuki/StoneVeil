import Phaser from 'phaser';
import { GameState } from '../systems/GameState';

export class TitleScene extends Phaser.Scene {
  constructor() { super('Title'); }
  create(): void {
    this.add.text(640, 200, 'STONEVEIL', { fontFamily: 'monospace', fontSize: '84px', color: '#9fd8ff' }).setOrigin(0.5);
    this.add.text(640, 275, 'Surviving the labyrinth as a Barbarian', { fontFamily: 'monospace', fontSize: '22px', color: '#6fb8e8' }).setOrigin(0.5);
    const mk = (y: number, label: string, fn: () => void) => {
      const t = this.add.text(640, y, label, { fontFamily: 'monospace', fontSize: '30px', color: '#ffffff', backgroundColor: '#12306a', padding: { x: 18, y: 8 } })
        .setOrigin(0.5).setInteractive({ useHandCursor: true });
      t.on('pointerover', () => t.setColor('#ffe28a')).on('pointerout', () => t.setColor('#ffffff')).on('pointerdown', fn);
    };
    mk(400, 'New Game', () => { GameState.reset(); this.scene.start('Hub'); });
    if (GameState.hasSave()) mk(470, 'Continue', () => { GameState.load(); this.scene.start('Hub'); });
    this.add.text(640, 690, 'Player sprite: xzany "Top-Down Adventurer" (placeholder until added)', { fontFamily: 'monospace', fontSize: '14px', color: '#5577aa' }).setOrigin(0.5);
  }
}
