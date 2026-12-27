# KAT Visible Medical

Client-side extension for ACE3 + KAT Advanced Medical that renders applied medical equipment and wound-severity blood stains on patients.

> **Prototype:** Default offsets are tuned for vanilla uniforms. Injury stains have not yet been tested in multiplayer or on modded uniforms.

| Equipment | State tracked | Model |
| --- | --- | --- |
| King LT | `kat_airway_airway_item` | custom |
| Guedel tube | `kat_airway_airway_item` | KAT |
| BVM / pocket BVM (face or King LT) | `kat_breathing_BVMInUse` + `katvis_main_bvm` | custom |
| 150 L / 300 L oxygen tank + hose | same | custom |
| Pulse oximeter (per hand) | `kat_breathing_pulseoximeter` + `kat_breathing_PulseOximeter_Attached` | KAT |
| Chest seal | `kat_breathing_activeChestSeal` | custom |
| Sternal IO, IVs per limb | `kat_pharma_IV` | custom |
| IV bags + line (pole or chest-clipped) | `ace_medical_ivBags` | custom |
| Vitals monitor (BP cuff + SpO2 clip) | `kat_circulation_AED_X_VitalsMonitor_*` | custom |
| AED / AED-X + cables | `kat_circulation_Defibrillator_Provider` | Arma / KAT |
| AED pads | `kat_circulation_DefibrillatorPads_Connected` | custom |
| Tourniquet (per limb) | `ace_medical_tourniquets` | custom |
| Bandages (per body part, toggleable) | `ace_medical_bandagedWounds` (when no open wounds remain) | custom |
| Uniform blood/soot stains & blood pool (toggleable) | `ace_medical_openWounds`, `_bandagedWounds`, `_stitchedWounds`, `ace_medical_hemorrhage` | Arma |

## Requirements

- CBA_A3
- ACE3
- KAT Advanced Medical

KAT models are referenced by path, not redistributed. Servers with signature verification need the mod's `.bikey`.

## How it works

Every 0.5s each client checks nearby units' synced ACE/KAT medical variables and spawns local props attached to the body. Medical state is never modified, and players without the mod simply do not see the props.

- Units within the configured render distance are checked in small per-frame batches.
- Joint-tracked props, hoses, IV lines, and cables only update when the patient moves, with throttling at distance or off-screen.
- Hoses, cables, finger clips, and blood pools only render within half of the render distance.
- Props are hidden while inside vehicles (`attachTo` limitation), while uniform blood stains stay visible. Airway tubes are hidden on yourself in first person.
- Chest props shift outward automatically when wearing a vest.
- Since KAT does not sync which BVM variant is being used, the medic's client broadcasts `katvis_main_bvm` when ventilating with a pocket BVM or oxygen tank and clears it afterward. Without the mod on the medic, others see a standard BVM.

## Injury severity

Shows wound severity directly on the uniform (toggleable via **Show injury severity** in CBA settings), including on unconscious or dead units.

| Level | Uniform appearance | Typical cause |
| --- | --- | --- |
| 1 (light) | Small marks | Cuts, single limb gunshot |
| 2 (severe) | Large stains | Torso/head gunshot, multiple hits, grenade |
| 3 (critical) | Heavy coverage with dark clots or soot | Close blast, vehicle explosion |

- **Fresh vs. dried:** Bright red while any wound is bleeding; dries to dark red-brown once bandaged or stitched, keeping the same coverage until fully healed.
- **Soot/burns:** Grey-black scorching for blasts and burns.
- **Blood pools:** Placed beneath stationary unconscious or dead bleeding units, scaled by bleed rate, leaving a small dried pool once bleeding stops. Omitted on steep slopes, in water, or from burns alone.

### Scoring

Each body part scores `sum(amount * damage * classWeight)` (head weighted 2x, torso 1.3x; stitched wounds count half; bruises ignored). The final level is the higher of total score and worst-part score (configured in `addons/main/props.sqf`):

| Level | Total | Worst part |
| --- | --- | --- |
| 1 (light) | 0.05 | 0.05 |
| 2 (severe) | 2.0 | 1.4 |
| 3 (critical) | 8.0 | 4.5 |

Bleeding units with `ace_medical_hemorrhage >= 2` are at least level 2. Blast damage is inferred from fragment wounds (cuts, punctures, avulsions) spread across multiple body parts. If ACE bandage reopening is disabled, ACE drops duplicate bandaged-wound counts, which can lower the score after bandaging.

### Limitations

- Requires uniforms with replaceable hidden selections (`setObjectTexture`); transparent selections (e.g., ghillie strips), screens, and missing textures are skipped.
- Per-limb placement of light wounds only applies to vanilla NATO uniform models (`katvis_main_stainModels`, where both arms share a UV region); other uniforms distribute marks across the full texture.
- Vests, helmets, and faces are untouched (no script texture override on gear).
- Up to `katvis_main_stainLimit` (48) UI-to-texture render targets (~5 MB VRAM each) are active at once, shared across units with matching uniforms and states. Variation is seeded from the unit's network ID.

## Fitting modded uniforms

Settings are under **Addon Options > KAT Visible Medical > Uniform fit**.

- **Sliders:** Global offsets (in cm) for arms, legs, chest without vest, and chest with vest. Client-side unless forced by the server.
- **Placement tuner:** Per-uniform/vest/headgear fine-tuning:
  1. Enable **Placement tuner** in CBA settings.
  2. ACE-interact with a unit wearing the gear -> **Tune medical props**.
  3. Adjust with the numpad:

| Key | Action |
| --- | --- |
| 4/6, 2/8, 3/9 | Move X / Y / Z (1 cm) |
| Shift + move | Rotate around axis (5 deg) |
| Ctrl + move/rotate | Fine step (2 mm / 1 deg) |
| + / - | Scale |
| / | Reset current prop |
| 0 | Next prop |
| 5 | Export all custom fits to clipboard and `.rpt` (`[KATVIS]`) |
| . | Save and exit |

Changes save to `profileNamespace` and apply to all units wearing the same model. To bundle custom fits in the mod, paste exported entries into `addons/main/fits.sqf`.

## Quick test in Eden

Look at a unit in Eden preview and run in the debug console (local exec):

```sqf
cursorObject setVariable ["kat_airway_airway_item", "Larynxtubus", true]; // or "Guedeltubus"
cursorObject setVariable ["kat_breathing_pulseoximeter", true, true];
cursorObject setVariable ["kat_breathing_PulseOximeter_Attached", [1, 1], true];
cursorObject setVariable ["kat_circulation_DefibrillatorPads_Connected", true, true];
```

## Building

Built with [HEMTT](https://hemtt.dev/):

```bash
hemtt check
hemtt release
```

## License

Arma Public License Share Alike (APL-SA), see [LICENSE.md](LICENSE.md).

Unofficial community extension, not affiliated with or endorsed by the ACE3 or KAT teams. Uses assets from the player's installed [KAT Advanced Medical](https://github.com/KAT-Advanced-Medical/KAM) and builds on [ACE3](https://github.com/acemod/ACE3).
