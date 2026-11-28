import Phaser from 'phaser';
import { GameState as G } from '../systems/GameState';

const HEAL_COST = 10, HEAL_AMOUNT = 25, TORCH_COST = 40, TORCH_STEP = 30, TORCH_MAX = 400;

export class HubScene extends Phaser.Scene {
  private info!: Phaser.GameObjects.Text;
  private msg!: Phaser.GameObjects.Text;
  constructor() { super('Hub'); }

  create(): void {
    this.add.text(640, 70, 'RAPHDONIA', { fontFamily: 'monospace', fontSize: '56px', color: '#9fd8ff' }).setOrigin(0.5);
    this.info = this.add.text(640, 190, '', { fontFamily: 'monospace', fontSize: '28px', color: '#ffffff', align: 'center' }).setOrigin(0.5);
    this.msg = this.add.text(640, 600, '', { fontFamily: 'monospace', fontSize: '22px', color: '#ffe28a' }).setOrigin(0.5);

    this.button(640, 320, 'Pay Tax', () => this.payTax());
    this.button(640, 385, `Heal (+${HEAL_AMOUNT} HP, ${HEAL_COST}g)`, () => this.heal());
    this.button(640, 450, `Upgrade Torch (${TORCH_COST}g)`, () => this.upgradeTorch());
    this.button(640, 535, 'Enter Labyrinth', () => this.say('The labyrinth is not built yet...'));
    this.refresh();
  }

  private button(x: number, y: number, label: string, fn: () => void): void {
    const t = this.add.text(x, y, label, { fontFamily: 'monospace', fontSize: '26px', color: '#ffffff', backgroundColor: '#12306a', padding: { x: 16, y: 7 } })
      .setOrigin(0.5).setInteractive({ useHandCursor: true });
    t.on('pointerover', () => t.setColor('#ffe28a')).on('pointerout', () => t.setColor('#ffffff')).on('pointerdown', fn);
  }

  private refresh(): void {
    this.info.setText(`Month ${G.month}   HP ${G.hp}/${G.maxHp}   Gold ${G.gold}\nTax due: ${G.tax}   Torch radius: ${G.torchRadius}`);
    G.save();
  }
  private say(s: string): void { this.msg.setText(s); }

  private payTax(): void {
    if (G.gold < G.tax) {
      this.scene.start('GameOver', { reason: `You owed ${G.tax} gold but had only ${G.gold}.` });
      return;
    }
    G.gold -= G.tax; G.month += 1;
    this.say(`Tax paid. Month ${G.month} begins.`); this.refresh();
  }
  private heal(): void {
    if (G.gold < HEAL_COST) return this.say('Not enough gold.');
    if (G.hp >= G.maxHp) return this.say('Already at full health.');
    G.gold -= HEAL_COST; G.hp = Math.min(G.maxHp, G.hp + HEAL_AMOUNT); this.refresh();
  }
  private upgradeTorch(): void {
    if (G.gold < TORCH_COST) return this.say('Not enough gold.');
    if (G.torchRadius >= TORCH_MAX) return this.say('Torch is at maximum.');
    G.gold -= TORCH_COST; G.torchRadius += TORCH_STEP; this.refresh();
  }
}
