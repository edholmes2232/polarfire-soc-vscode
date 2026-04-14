# PolarFire SoC VS Code Template

Dev container for building and debugging PolarFire SoC (MPFS) bare-metal projects in VS Code. Includes the SoftConsole 2022.2 toolchain, Libero 2025.2, OpenOCD, Renode, and clangd.

## Prerequisites

- Docker
- VS Code with the Dev Containers extension
- Microchip license files at `~/Microchip/license/` on the host
- Libero vault at `~/Microchip/vault/` on the host
- For hardware debug: FlashPro6 via USB with a udev rule (MODE="0666")

## Getting started

1. Clone this repo (or use it as a GitHub template).
2. Drop your SoftConsole project folder into the repo root. This is the folder that contains `.project` and `.cproject`.
3. Open in VS Code, reopen in the dev container when prompted.
4. `Ctrl+Shift+B` to build. Pick a config when asked (LIM-Debug, LIM-Release, etc).
5. Run "Generate compile_commands.json" task once so clangd picks up your includes.
6. F5 to debug.

The build system finds your project automatically by looking for `.project`, so nothing is hardcoded.

## Tasks

All accessible via `Ctrl+Shift+P` > "Tasks: Run Task":

- Build                          -- compile the selected config (`Ctrl+Shift+B`)
- Clean                          -- clean the selected config
- Rebuild (Clean + Build)        -- clean then build
- Generate compile_commands.json -- build with `bear` to capture compile commands for clangd
- Launch OpenOCD Server          -- start OpenOCD for hardware debug (handles USB/hidraw setup)
- Kill OpenOCD Server            -- stop OpenOCD
- Launch Renode Server           -- start Renode emulator on port 3333
- Kill Renode Server             -- stop Renode
- Create SoftConsole Workspace   -- import project into a local Eclipse workspace for SoftConsole
- Build via SoftConsole (Headless) -- build using Eclipse CDT headless builder
- Launch SoftConsole             -- open SoftConsole GUI (auto-creates workspace first)
- Launch Libero                  -- open Libero SoC for FPGA design (needs X11)

After building, `build/latest.elf` is a symlink to whichever ELF was last built. All debug configs point at this.

## Debugging

F5 opens the debug config picker. Options:

- OpenOCD: Debug All Harts (Hardware)  -- reset, load, break at e51
- OpenOCD: Attach All Harts (Hardware) -- attach without reset/load
- OpenOCD: Debug Hart 0 (E51)         -- single hart
- OpenOCD: Debug Hart 1 (U54_1)       -- single hart
- Renode: Debug All Harts (Emulation)  -- no hardware needed

OpenOCD configs automatically start/stop the server. FlashPro6 must be connected and USB passed through to the container.

## clangd

Code navigation uses clangd, not Microsoft C/C++ IntelliSense. Run "Generate compile_commands.json" after your first build (or after switching configs) so clangd knows your include paths.

The `.clangd` file at the repo root remaps GCC-specific flags that clang doesn't understand.

## SoftConsole

The project stays compatible with SoftConsole. "Launch SoftConsole" will create the workspace and open the GUI with the project ready. You can also use "Build via SoftConsole (Headless)" to build without opening the GUI.

The `softconsole-workspace/` directory is gitignored and ephemeral.

## Hidden files

Eclipse project files (`.project`, `.cproject`, `.settings/`, `*.launch`) are hidden from the VS Code explorer to reduce clutter. They're still on disk and SoftConsole uses them normally. To see them, toggle `files.exclude` in `.vscode/settings.json`.

## File layout

```
.clangd                       # clangd flag remapping for RISC-V cross-compilation
.devcontainer/                # container definition (Dockerfile, devcontainer.json)
.vscode/
  build.sh                    # generic build wrapper (auto-detects project dir)
  setup_eclipse_workspace.sh  # creates softconsole-workspace/ and imports project
  start_openocd.sh            # OpenOCD launcher with USB/hidraw fixups
  tasks.json                  # all build/debug/tool tasks
  launch.json                 # GDB debug configurations
  settings.json               # editor, clangd, and file visibility settings
<your-project>/               # SoftConsole project (.project, .cproject, src/, ...)
```
