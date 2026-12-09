# Art direction studies

Three renders of the same first-person moment (casting hands, a swarm of fodder, elites, a boss, three teammates' spells), each in a different style and setting. The scene is procedural, so shapes are placeholders: judge rendering, palette and readability, not the models.

| File | Direction | Setting |
| --- | --- | --- |
| `ink.png` | **Inked Arcana**: three-band cel shading, ink outlines, hatched shadows | Warped castle with a rift in the sky |
| `prism.png` | **Prismatic Void**: faceted flat shading, no dark lines, light rims and silhouette edges | Crystalline dimension over a void |
| `paint.png` | **Painted Relic**: soft shading, brush mottling, a painterly (Kuwahara) filter | Ancient temple with a portal gate |

Shared rules in all three: the environment stays in one muted hue family while enemies, each player's spells and the boss each get their own saturated hue; teal-trimmed slabs mark wall-run surfaces; the HUD is a crosshair and one bar.

## Re-rendering

```sh
npm i three@0.170            # anywhere outside the repo
THREE_DIR=/path/to/node_modules/three node src/render.mjs . 2
```

Needs Node with Playwright and Chromium. Palettes and lighting per style are at the top of `src/scene.js`.
