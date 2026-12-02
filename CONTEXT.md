# Atari 2600 Paratrooper ("stellatrooper.s") — Project Context

## Build & Testing
- **Assembler**: DASM (`dasm stellatrooper.s -f3 -v5 -lstellatrooper.lst -ostellatrooper.bin`)
- **Emulator**: Stella (`Alt+L` to verify locked **262** NTSC scanlines; `` ` `` to open the debugger)
- **ROM Format**: 8 KB Atari 2600 **F8 bankswitching** (`$0000–$0fff` Bank 0, `$1000–$1fff` Bank 1, both `rorg $d000`, hotspots at `$1ff8`/`$1ff9` via `BANK_SWITCH` macro)

---

## Architecture & Bank Layout

### Bank 0 (`$0000–$0fff` / `rorg $d000`)
- **Startup & Frame Loop**: `startGame` (initializes `SP = #$ff` via `txs`, clears TIA/RAM, enters `STATE_TITLE`), `frameStart`, `Loop2`, `joystick`, `setup_p1_m1`, `trigger_sfx0`.
- **Main Display Kernel**: `loop_003` (`ALIGN 256`) through `nosprite2` — 2-scanline multiplexed kernel drawing `base` (`PF2`), rotating turret (`P1`), multiplexed enemies/explosions (`P0` up to 6 slots with `sortSprites`/`pri0`/`res0`/`zrtsprt` flicker management), and active-slot-skipped missiles (`M1`).
- **Foxholes, Score & Overscan**: `overscan`, `fhLine5` (`ALIGN 256`), `drawScore` (`drloop2`), `drawScoreEnd`, `ovs` (`ovs_title`, `ovs_dying`, `ovs_gameover`, `ovs_wait`), `firebutton`, `decscore`, `explosion`, `spawn_wave`, `init`.
- **Title & Game Over UI**: `draw48Row` (48-pixel 6-char text renderer), `titleScreen`, `gameOverBanner`.
- **Bank 0 Data & Relocation**:
  - `org $0e80 / rorg $de80`: Mirrored trampolines (`oddframe`, `call_sfx_b1`, `call_coll_b1`). **Everything before `org $0e80` must stay `< $0e80`.**
  - `org $0f00 / rorg $df00`: Lookup tables (`p1hposlist..istatus`) + `startNewGame` (placed here to keep `< $0e80` under limit). Must stay `< $0ffa`.
  - `org $0ffa`: Reset/NMI/IRQ vectors (`startGame`).

### Bank 1 (`$1000–$1fff` / `rorg $d000`)
- **AI State Machine (`b1_objectStart`)**: `get_new_object` (`0`), `find_hole` (`1`), `trooper_hit` (`2`), `man_falling` (`3`), `trooper_falling` (`4`), `helicopter_ride` (`5`), `plane_init` (`6`), `plane` (`7`), `bomb` (`8`), `groundkill` (`9`), `diver` (`A`), `killAllButMe` (`B`), `trooper_attack` (`C`), `trooper_jump` (`D`), `heli_falling` (`E`), plus `hit_turret`.
- **Offloaded Logic**: `collision_b1` (with `width_b1`, `shapeheight_b1`, `status_points_*_b1`), `update_sfx_b1` (2-channel TIA sound engine), `incscore_b2`, `set_sfx0_b1`, `inc_wave_kills_b1`.
- **Mirrored Trampoline (`org $1e80 / rorg $de80`)**: `b1_oddframe`, `b1_call_sfx`, `b1_call_coll`, `b1_objectStart`. Uses distinct `b1_*` labels so DASM has no duplicate global symbol names, while staying byte-identical at `$d000` (`b1_startGame`) and `$de80`. **Everything before `org $1e80` must stay `< $1e80`.**
- **Vectors (`org $1ffa`)**: `b1_startGame`.

---

## RAM & Page-Alignment Rules (Do Not Break)
- **`$80–$e3` (`variables`)**: Persistent zero-page game state (`$e4–$ef` are currently free).
- **`$f0–$fb` (`seg2`)**: Kernel scratch (`spritePointer..colorhi`), reused by `drawScore` and `draw48Row`. **Never `jsr` while `$f0–$fb` holds live kernel values** without restoring them afterward (see `gameOverBanner` Lines 40–41).
- **Stack (`$fc–$ff`)**: Safe at `SP = #$ff` (`4` bytes max during `titleScreen`/`draw48Row`; `6–8` bytes during overscan after `drawScore`).
- **Page Alignments (`ALIGN 256`)**:
  1. `loop_003`: Entire kernel (`loop_003..nosprite2`) must stay on one page (zero branch page-cross cycles).
  2. `fhLine5`: `fhLine5..drawScoreEnd` (`drloop2`) must stay on one page.
  3. `p1shlo`: `p1shlo`, `ship0..ship7`, `d0..d9`, `digit`, and `incscore` (191 bytes) share one page (`#>ship0 == #>d0`).
  4. `shape0`: `shape0..shapend`, `textFont`, and `bannerStrings` (249 bytes) share one page (`#>shape0 == #>textFont`, and `bannerStrings` must not cross a page boundary).
  5. `colors`: `color0..color19` must sit at the exact same low-byte offsets as `shape0..shape19` (`P0_shapeLowByte == colorlo`). `draw48Row` (`d48_loop`) follows `colors` and stays inside the same page.

---

## Scanline & Cycle Timing Notes (262 NTSC Locked)
- **Frame Budget**: `3` VSYNC + `37` VBLANK (`TIM64T = #44`) + `192` Active + `30` Overscan (`TIM64T = #35`, no `sta WSYNC` in `ovs_wait` so `frameStart`'s `sta WSYNC` hits Overscan Line 30).
- **`draw48Row`**:
  - Splits `$f1/$f3/$f5` (Line 1) and `$f7/$f9/$fb` (Line 2) so Line 1 never exceeds 76 cycles.
  - Shifts `HMP0 = #$10`, `HMP1 = #$20` so Copy 1 finishes before cycle 44 (`sta GRP1`).
  - Clears both `VDEL` old latches at exit (`sta GRP1; sta GRP0; sta GRP1`) to prevent stale top-row artifacts on `P0`.
- **Single-Scanline Cycle Margins**:
  - `titleScreen` puts `calcPosP1` on a fresh `sta WSYNC` line (`ts_pad3`) and bounds title helicopter `hpos` to `$18..$7f`.
  - `joystick` relies on `foxholes` bit 7 being set during `STATE_DYING` so `joyCheckLeft` stays `< 76` cycles (no `262/263` jitter when moving left).
  - `missleFrameOK` puts `sta WSYNC` before `jsr calcPosP1`.
  - `gameOverBanner` uses `vline = #SCREEN_HEIGHT - 20`.

---

## Implemented Gameplay Mechanics
- **States**: `STATE_TITLE` (animated title + helicopter + bunker) → fire button starts `STATE_PLAY`; Console Reset also starts `STATE_PLAY`.
- **Shooting & Scoring (BCD)**:
  - Firing deducts **25 points** (`#$25` via `decscore`).
  - Points: Helicopter `500`, Plane `750`, Bomb `150`, Parachute `250`, Direct trooper `100`, Wave clear `200`.
  - Smart missile multiplexing skips inactive slots (`60 Hz` for 1 active missile, `30 Hz` for 2, `20 Hz` for 3).
- **Turret Damage Penalty (`hit_turret`)**:
  - Bomb or falling-helicopter hits on the turret do **not** end the game.
  - Each hit decrements `maxShots` by `1` (`3 → 2 → 1`, minimum `1`) and sets `shotPenaltyTimer = #150` (`150 * 2` frames = **5 seconds**).
  - Turret blinks **blue** (`#$9c`/`#$00`) at `2` allowed shots, **red** (`#$44`/`#$00`) at `1` allowed shot, and restores to solid `3` shots when `shotPenaltyTimer` hits `0`.
- **Endgame (4 Paratroopers Only)**:
  - Troopers `1–3` fill the 3 foxholes on one side (`foxholes` bits `5–3` left, `2–0` right).
  - The **4th** paratrooper landing on a full side triggers `endgame` (`KILL_ALL_BUT_ME` → `TROOPER_ATTACK` → `TROOPER_JUMP`), blowing up the turret (`p1pos = #$0d`, `STATE_DYING` → `STATE_GAMEOVER` with fire-to-restart).
- **Helicopters & Waves**:
  - Helicopters spawn at far left (`$07`) or far right (`$94`), bob vertically (`$04`/`$84` between `vpos = $30` and `$48`), and use the **Carry flag** (`clc` = on screen, `sec` = cleared) from `checkHpos` so right-side spawns (`hpos >= $80`) are not misread as negative/cleared.
  - `waveNumber` scales enemy spawn mask, max simultaneous planes (`planeCount` properly decremented on clear/kill), helicopter drop rate/chance, bomb multi-copy spread (`1–3` bombs), and enemy speed.
- **Audio (`update_sfx_b1`)**:
  - `AUD0`: priority-ordered SFX (`SFX_FIRE` < `SFX_HIT` < `SFX_EXPLOSION` < `SFX_LAND` < `SFX_WAVE` < `SFX_GAMEOVER`).
  - `AUD1`: ambient enemy audio (bomb whistle > helicopter rotor > plane jet).