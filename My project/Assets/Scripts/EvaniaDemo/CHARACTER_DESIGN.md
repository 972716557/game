# Kael Wandering Blade Character Design

## Role

`Kael` is a fast wandering swordsman inspired by the supplied turnaround sheet.
He should read as agile, practical, and road-worn rather than magical:

- messy black hair and focused grey-blue eyes
- dark fitted travel coat and trousers
- deep red scarf and torn cape tail for motion readability
- silver right shoulder guard, forearm plate, and knee guards
- brown leather belt harness, pouches, gloves, and boots
- simple one-handed steel sword with a red cloth charm

## In-Game Pixel Model

- Frame size: 104 x 80 pixels
- Anchor: bottom center
- Facing: right by default, flip horizontally for left
- Read priority at small scale:
  1. red scarf/cape silhouette
  2. silver shoulder guard
  3. dark slim body
  4. brown belts and boots
  5. steel sword line

## Palette

- Scarf / cape: `#8A2326`, `#541A1C`
- Hair: `#181619`, `#322B2C`
- Coat / trousers: `#1B1D23`, `#30333B`
- Steel armor: `#B2B0AB`, `#E8E6DE`, `#60605E`
- Leather: `#63402B`, `#362720`
- Skin: `#CC9770`
- Sword core: `#EBE8E0`
- Slash accent: muted red `#9C2A2C`

## Animation Set

| Animation | Frames | FPS | Description |
| --- | ---: | ---: | --- |
| idle | 4 | 2 | scarf resting, sword ready, slight breathing |
| walk | 4 | 8 | alternating boots, cape/scarf lift |
| attack_light | 4 | 12 | forward lean, arm extension, diagonal steel slash, recovery |
| hit_spark | 4 | 18 | pale steel spark with muted red impact streak |

## Attack Timing

- total duration: `320ms`
- hit frame: `140ms`
- range: `1.22 world units`
- hit feel: quick lunge, diagonal sword line, small monster knockback
- visual feedback: steel slash trail, red cloth afterimage, pale hit spark

## Control Map

- move: WASD / arrow keys
- interact: E
- attack: Space / J / left mouse

## Phaser Integration Notes

Use stable manifest keys if this is moved into Phaser:

```ts
export const characterAssets = {
  kaelIdle: "characters/kael-wandering-blade/idle.png",
  kaelWalk: "characters/kael-wandering-blade/walk.png",
  kaelAttackLight: "characters/kael-wandering-blade/attack-light.png",
  slash: "fx/wayfarer-slash.png",
  hitSpark: "fx/wayfarer-hit-spark.png",
} as const;
```

Combat timing should live in simulation state. Phaser scenes should only translate input into an `attack` action and render the returned animation state.
