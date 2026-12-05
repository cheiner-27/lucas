# Engine choice: Godot 4.7

**Decision:** Godot 4.7.2 stable, with statically typed GDScript for gameplay, Jolt physics (built in since 4.4) and the Forward+ renderer on desktop. If a hot loop ever outgrows GDScript (the enemy swarm is the likely one), that one system moves to C# or a GDExtension written in C++ or Rust. The rest of the game stays in GDScript.

## What the game asks of an engine

From the design answers:

| Need | Why it matters |
| --- | --- |
| Slick first-person movement: sprint, slide, wall run, double jump, blink | We need to own the character controller completely, tick by tick, with interpolation so it is smooth at any refresh rate. |
| Hundreds of enemies at peak, screen-clearing spells | Needs a plan for swarms: batched rendering and no physics body plus script per enemy. |
| Stylized cel-shaded look | Custom shaders should be quick to write and iterate on. |
| Co-op at launch, PC on Steam, Early Access | Networking, Steam lobbies and P2P, Windows and Linux (Steam Deck) builds. |
| Hobby project, no deadline | Low cost, low friction, fast iteration, a small team. |

## The three candidates

| | Godot 4.7 | Unity 6 | Unreal 5 |
| --- | --- | --- | --- |
| License | MIT. No fees or royalties, ever. | Free tier up to a revenue threshold, then paid seats. The 2023 runtime fee episode (since withdrawn) cost it a lot of trust. | Free until a product earns $1M gross, then a 5% royalty. |
| Iteration speed | Editor opens in seconds, scripts reload live, projects stay small. Scenes and resources are text, so they diff and merge in git. | Good, but domain reloads and asset imports slow down as projects grow. | Heavy editor and C++ compile times. Blueprints are fast to iterate but hard to review and diff. |
| FPS movement | You write the controller on `CharacterBody3D`. That is what we want for wall running and blink anyway. | Write your own, or buy a kinematic controller asset. | `CharacterMovementComponent` is excellent for walking and replication, but custom moves like wall running mean working around it. |
| Hundreds of enemies | `MultiMeshInstance3D` and the server APIs for batching. C# or GDExtension for the hottest loop. | Strongest option here: DOTS/ECS is built for this. | Mass Entity and Niagara can do it, with a lot of setup. |
| Cel shading | A short shader with `diffuse_toon`. This demo's world shader is about 100 lines. | Shader Graph in URP works well. | A deferred PBR renderer. Toon looks usually mean post-process tricks or engine changes. |
| Co-op | High-level multiplayer API over ENet or WebRTC. GodotSteam (community, mature) for lobbies and Steam P2P. You design prediction yourself. | Netcode for GameObjects, or third-party (Mirror, Fish-Net, Photon). | Best built-in replication, including predicted character movement. |
| Automation | Everything runs headless: tests, level generation, screenshots, video capture, web export. | Batch mode works, but is heavier. | Commandlets work, but are heavy. |

## Why Godot for this game

1. **The movement is ours.** Godot provides a clean kinematic body, Jolt for collision queries, and a 120 Hz physics tick with interpolation. The controller in `game/player/player.gd` is plain code we fully control, which is what a Mirror's Edge style move set needs.
2. **The look is cheap.** Cel shading, ink outlines and glowing rune markings took a few small shaders. Unity would also be fine here; Unreal would fight us.
3. **Cost and control.** MIT license, no seats, no royalties, no account. For a hobby project heading to Early Access that removes a whole category of risk.
4. **Iteration and tooling.** Text scenes, a fast editor, and a fully scriptable headless mode. This is also why the demo could be built and verified from a cloud session with no GPU or display: the tests, the course-running bot, the level generator and the video capture all run from the command line.
5. **Co-op is planned into the movement.** The player only moves through `simulate(input_frame, delta)`, one fixed tick at a time. The same function serves keyboard input, scripted tests and the demo bot, and it is the shape client-side prediction needs: record inputs, replay them after a server correction.

## Risks, and the plan for each

- **Hundreds of enemies (the biggest technical risk in the design).** Do not make each enemy a `CharacterBody3D` with its own script. Keep enemies in packed arrays inside one manager, steer them with a flow field toward the players, draw each type with a `MultiMeshInstance3D`, and resolve hits with a spatial hash or `PhysicsServer3D` shape queries. If GDScript becomes the bottleneck, port that manager to C# or GDExtension. Projectiles use the same pattern. **Measured** in the swarm sandbox ([SWARM.md](SWARM.md)), all in GDScript: 500 chasing enemies cost about 2 ms a frame and 1000 about 3 ms; 2000 drop to about 100 fps, where the movement loop is the cost. Hundreds are fine in GDScript; thousands would want that loop ported.
- **Co-op networking.** Godot's built-in multiplayer is simpler than Unreal's replication, so plan for host-authoritative co-op with client prediction for the local player. The input-frame design above covers the movement side.
- **Console ports.** Godot has no official console export; that goes through porting companies. Not a concern for PC and Steam Early Access, but worth knowing.

## Versions and provenance

- Godot 4.7.2 stable, from the official download site. The editor archive and the export templates were checked against the SHA-256 and SHA-512 sums published in independent Arch Linux AUR packages before use.
- Physics: Jolt (`3d/physics_engine="Jolt Physics"`), 120 ticks per second with physics interpolation.
- Rendering: Forward+ on desktop. The web export uses the Compatibility renderer (WebGL 2).
