// Single typed global state. Everything mutable about a run lives here.
export interface SaveData {
  month: number; gold: number; hp: number; maxHp: number;
  torchRadius: number; equippedEssences: (string | null)[]; floorsCleared: number;
}
const KEY = 'stoneveil_save_v1';

class GameStateImpl implements SaveData {
  month = 1; gold = 20; hp = 100; maxHp = 100;
  torchRadius = 150; equippedEssences: (string | null)[] = [null, null, null];
  floorsCleared = 0;
  muted = false;
  get tax(): number { return 50 * Math.pow(2, this.month - 1); }

  reset(): void {
    this.month = 1; this.gold = 20; this.hp = 100; this.maxHp = 100;
    this.torchRadius = 150; this.equippedEssences = [null, null, null];
    this.floorsCleared = 0; this.save();
  }
  save(): void {
    try {
      const d: SaveData = {
        month: this.month, gold: this.gold, hp: this.hp, maxHp: this.maxHp,
        torchRadius: this.torchRadius, equippedEssences: this.equippedEssences,
        floorsCleared: this.floorsCleared,
      };
      localStorage.setItem(KEY, JSON.stringify(d));
    } catch { /* storage unavailable */ }
  }
  load(): boolean {
    try {
      const raw = localStorage.getItem(KEY);
      if (!raw) return false;
      Object.assign(this, JSON.parse(raw) as SaveData);
      return true;
    } catch { return false; }
  }
  hasSave(): boolean {
    try { return !!localStorage.getItem(KEY); } catch { return false; }
  }
}
export const GameState = new GameStateImpl();
