# How 0.99Full works

## From game startup to a displayed frame

1. [The ARK callback](../src/start.c) checks the board, game ID, version, module and memory partition. It selects Europe (UCES00044) or USA (UCUS98618) for disc version 1.00. It reserves 60 KiB at `0x09ff0000` and declines installation if the allocation lands elsewhere.
2. [The loader](../src/loader.c) checks 33 code ranges. It unpacks the shared renderer, applies the US address adjustments only for UCUS98618, verifies the regional arena CRC and applies 688 reversible word edits. It flushes the affected cache lines and checks the new CRCs. On failure it applies the same masks again. If recovery cannot be confirmed it keeps the arena allocated, because a jump may still point into it.
3. [The capture hooks](../src/render/hooks.S) record the current view, world and palette packets as the game builds its graphics list. [The renderer](../src/render/render.c) validates the list and the player's actor, generation and skeleton before editing transforms. It rejects ambiguous or invalid inputs.
4. [Matrix interpolation](../src/render/matrices.h) uses the previous and current poses. It blends the 47 bone matrices and corrects rigid rotations. A cut resets history. A newly visible player can keep the current body pose while the camera continues to interpolate. Separate checks cover [mounts](../src/render/mount.c), [train cars](../src/render/rail.h) and [small enemies](../src/render/swarm.h).
5. [Presentation](../src/display/present.S) queues a finished buffer for VBlank. [Early queueing](../src/display/queue.S) can overlap the wait with work on the next list. The frame, target refresh and buffer must still match. Full keeps shadows and V-Sync enabled.
6. [The scheduler](../src/display/frame.S) tracks pressure across frames. Repeated overruns return control to the game's normal cadence. [Recovery](../src/display/recovery.S) can retry early after a short run of light frames. Each retry has to pass the scene checks again.

The goal is smoother presentation at the original gameplay speed. The plugin adjusts presentation and tick gates. It does not globally double the simulation rate or set the CPU clock. Timing, physics and scripted events still require playtesting.

## Memory and patch layout

| Location | Responsibility |
| --- | --- |
| [patches/](../patches/inline.S) | Sparse in-place replacements. Unmarked words, including delay slots, stay untouched. |
| [src/arena.ld](../src/arena.ld) | Link layout for the first 32 KiB of the arena |
| `+0x0000–0x3fff` | Hooks, transform capture, timing, queue checks and history |
| `+0x4000–0x7fff` | Frame scheduling and pose updates |
| `+0x8000–0xbfff` | Geometry, visibility, clear commands and GE list handling |
| `+0xc000–0xefff` | Zero-initialized space including the normal cache |

The [US profile](../tools/usa.py) maps code spans and data references from the EU layout. The build translates the destinations of direct calls and the low halves of split addresses, including return addresses. No per-frame region check is needed.

The [inline assembler](../tools/inline.py) records only the marked spans. Some operations move from one location to another. The build fills eight in-place spans and six arena spans from the selected input. These ranges are reserved in assembly with `.space`. The [packer](../tools/payload.py) stores changed words as XOR masks and omits empty 64-byte cache lines from the arena stream.

The redirection code in [src/scene/redirect.c](../src/scene/redirect.c) uses a strict list format and checks the vertex ranges before allowing direct GE reads. [The scene builder](../tools/scene.py) checks the compiler output before skipping two counter updates. Changes to the register allocation require a fresh review of that branch.

## Testing

The host suite uses simulated ARK callbacks, synthetic game memory, GE packets and a small interpreter for the linked MIPS recovery path. It checks loader rollback, model and version gates, matrix blending, presentation recovery and payload packing. It does not measure hardware frame rates or validate the complete game.

For a hardware report, include the console family, firmware, CPU clock, game version, location, steps to reproduce and whether the problem persists with the plugin disabled. Keep saves and game data private.
