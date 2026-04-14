#!/bin/bash
# Generic build script — auto-detects the project directory (containing .project)
# and runs make in the specified build configuration.
#
# Usage: build.sh <CONFIG> [make-targets...]
#   e.g. build.sh LIM-Debug           (defaults to: all)
#        build.sh LIM-Debug all
#        build.sh LIM-Debug clean
#        build.sh LIM-Debug clean all
#        build.sh "LIM-Debug (Custom Board)" all
#        build.sh LIM-Debug bear       (build + generate compile_commands.json)
#
# After a successful build, creates build/latest.elf symlink pointing to the
# output ELF so that launch.json can reference it generically.

set -e

# Ensure SoftConsole toolchain is on PATH
SC_INSTALL_DIR="/usr/local/microchip/SoftConsole-v2022.2"
export PATH="$SC_INSTALL_DIR/riscv-unknown-elf-gcc/bin:$PATH"

CONFIG="${1:?Usage: build.sh <CONFIG> [make-targets...]}"
shift

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Auto-detect the project directory (the one containing .project)
PROJECT_DIR=$(find "$REPO_ROOT" -maxdepth 2 -name ".project" \
    -not -path "*/softconsole-workspace/*" \
    -not -path "*/build/*" \
    -printf "%h\n" 2>/dev/null | head -1)

if [ -z "$PROJECT_DIR" ]; then
    echo "ERROR: No directory with a .project file found in $REPO_ROOT"
    exit 1
fi

PROJECT_NAME=$(basename "$PROJECT_DIR")
BUILD_DIR="$PROJECT_DIR/$CONFIG"

if [ ! -d "$BUILD_DIR" ]; then
    echo "ERROR: Build configuration directory not found: $BUILD_DIR"
    echo "Available configurations:"
    find "$PROJECT_DIR" -maxdepth 1 -type d -name "*-*" -printf "  %f\n" 2>/dev/null
    exit 1
fi

echo "Project: $PROJECT_NAME"
echo "Config:  $CONFIG"
echo "Dir:     $BUILD_DIR"
echo ""

cd "$BUILD_DIR"

# Handle bear mode — clean + build to capture compile_commands.json
if [ "${1:-}" = "bear" ]; then
    echo "Cleaning before bear capture (bear needs a real build to intercept)..."
    make clean 2>/dev/null || true
    echo ""
    echo "Building with bear to generate compile_commands.json..."
    bear --output "$REPO_ROOT/compile_commands.json" -- make -j"$(nproc)" all
else
    # Default to 'all' if no make targets given
    TARGETS="${@:-all}"
    make -j"$(nproc)" $TARGETS
fi

# After successful build, create build/latest.elf symlink
ELF="$BUILD_DIR/$PROJECT_NAME.elf"
if [ -f "$ELF" ]; then
    mkdir -p "$REPO_ROOT/build"
    ln -sf "$ELF" "$REPO_ROOT/build/latest.elf"
    echo ""
    echo "Linked: build/latest.elf -> $ELF"
fi
