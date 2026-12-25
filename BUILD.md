# Building 0.99Full Universal

For installation, use [INSTALL.txt](INSTALL.txt). Building from source is optional.

## Tools

Use a POSIX shell, GNU Make, Python 3.10 or newer, a host C11 compiler, [Zig 0.14.1](https://ziglang.org/download/#release-0.14.1) and the [PSPDEV toolchain](https://github.com/pspdev/pspdev/releases). The reference toolchain uses PSP GCC 15.2.0 and GNU binutils 2.44. The build uses the Python standard library.

Set `PSPDEV` to your toolchain directory and add its `bin` directory to your path. Set `ZIG` if Zig is not on your path.

```sh
export PSPDEV=/path/to/pspdev
export PATH="$PSPDEV/bin:$PATH"
export ZIG=/path/to/zig
make verify
```

The output is **`build/Daxter60.prx`**. The build leaves your game, the reference PRX and the release ZIP untouched. It never installs anything on a console.

## Two inputs, one result

**With the published plugin** — `make verify` uses the universal public beta in `Daxter60/Daxter60.prx`. This path needs no game dump. It checks the reference hash before reading the fixed XOR masks and six displaced instruction blocks. It assembles the in-place edits and checks their fingerprint before reusing those masks. It builds the renderer, frame scheduler, loader and scene routines from source.

**From source and your own games** — use this method with the source-only archive, or when editing `patches/`. It works without a previous PRX. Supply raw, unmodified module dumps from Daxter Europe (UCES00044) and USA (UCUS98618), both v1.00. The same PRX contains both profiles.

1. Start each game separately in PPSSPP with all game patches and cheats off. Pause after the main module loads.
2. In the memory debugger, save the bytes starting at `0x08804000` for `0x32EB1C` bytes. The end address is `0x08B32B1C` exclusive. For USA, a dump ending at `0x08B328D4` exclusive also works. Longer dumps starting at the same address are fine. A disc image, save state or ELF file has a different layout.
3. Save both raw dumps outside this project. Build from the project directory.

```sh
make verify GAME="/path/to/eu.bin" GAME_US="/path/to/us.bin"
```

This path verifies the original code ranges, reads displaced instructions, assembles all replacement instructions and generates the XOR masks locally. The dumps stay on your computer. Keep them and all intermediate files private.

## Commands

| Command | Result |
| --- | --- |
| `make` | Rebuild the plugin |
| `make test` | Rebuild and run host tests |
| `make verify` | Run the tests and match the public beta SHA-256 |
| `make clean` | Remove the generated `build/` directory |

Append `GAME="/path/to/eu.bin" GAME_US="/path/to/us.bin"` to any build command to build both profiles from the modules. Use `make test` for development. A changed binary will fail release verification by design.

Expected SHA-256 for the 45,042-byte universal beta

```text
8b1628da622444a63058df4e181b86dc7956e3e2ee0cf121797c2d21fcb160bc
```

The EU assembler layout is the common base. [The US address map](tools/usa.py) translates calls, global references and return addresses at build time. Changes to the generated renderer require reviewing the listed instruction offsets and its layout fingerprint.

## Troubleshooting

- If the builder rejects a module, verify the region, revision, start address and absence of other patches.
- If the GE redirect check fails, verify your PSP GCC version. The final branch depends on the exact register allocation in that function. Review its disassembly before changing the compiler check.
- On macOS, if a local PSP compiler needs additional dynamic library paths, set `PSP_HOST_LIBS` to their colon-separated directories before running Make.
- Run the host checks with `HOST_CC=clang make test` to select another host compiler.

See the [code guide](docs/architecture.md) and [licensing notes](NOTICE.md).
