# Kael 20-Pass Quality Report

Asset set: `Assets/Art/Characters/Kael/kael_action_sheet.png`

Runtime entry: `Assets/Scripts/EvaniaDemo/EvaniaDemoBootstrap.cs`

## Pass Results

1. Reference identity: pass - black hair, red scarf/cape, silver armor, black outfit, belts, sword preserved.
2. Readable silhouette: pass - idle, walk, run, slash, hurt, and recovery poses have distinct outlines.
3. Palette lock: pass - dominant black/red/silver/brown palette matches the reference.
4. Weapon continuity: pass - sword appears in all motion and combat frames.
5. Scarf continuity: pass - scarf/cape direction supports movement and attack momentum.
6. Armor continuity: pass - shoulder and arm armor remain visible across poses.
7. Idle usability: pass - two-frame idle loop is available.
8. Walk usability: pass - dedicated 8-frame human gait strip is available at `Assets/Art/Characters/Kael/kael_walk_sheet.png`; legs now alternate through contact, passing, and opposite-contact poses.
9. Run usability: pass - dedicated 6-frame sprint strip is available at `Assets/Art/Characters/Kael/kael_run_sheet.png`; the action sheet's two-frame run is now fallback only.
10. Attack readability: pass - four attack frames include windup, active arcs, heavy slash, and dash slash.
11. Hit feedback: pass - hurt reaction frame and separate impact spark are available.
12. Recovery readability: pass - recovery-ready frame is included.
13. Sprite sheet layout: pass - 4 by 3 grid with deterministic frame map.
14. Runtime loading: pass - Unity bootstrap loads the external sheet from `Application.dataPath`.
15. Fallback behavior: pass - procedural sprite generation remains available if the sheet is missing.
16. Movement model: pass - 2.5D constrained path movement remains active.
17. Walkable limits: pass - player still cannot enter trees/water/building areas outside the path pockets.
18. Combat window: pass - attack animation has an active hit timing at 0.14 seconds.
19. Enemy interaction: pass - monster receives hit reaction, knockback, HP decrement, and defeat reward.
20. Manual Unity verification: pending - open Play mode after Unity recompiles and confirm Shift uses the dedicated run cycle.

## Known Prototype Limits

- The current bootstrap uses runtime slicing rather than authored Unity `.anim` clips and prefabs.
- Jump/fall frames are documented in the skill target set, but this 2.5D scene keeps top-down movement by design.
- A future production pass should split Attack1, Attack2, Attack3, Heavy, Guard, Parry, Hurt, Downed, and Recovery into separate Animator states.
