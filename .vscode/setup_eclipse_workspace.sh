#!/bin/bash
# Create or refresh an Eclipse/SoftConsole workspace by importing the project.
# Auto-detects the project directory (containing .project).
#
# Usage: setup_eclipse_workspace.sh [--build <CONFIG_REGEX>]
#
# Without --build: import only (fast, no compilation)
# With --build:    import + clean + build matching configs
#   e.g. --build ".+/LIM-Debug"
#   e.g. --build ".+/.+"  (all configs)

set -e

SC_INSTALL_DIR="/usr/local/microchip/SoftConsole-v2022.2"
ECLIPSE="$SC_INSTALL_DIR/eclipse/eclipse"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
WORKSPACE="$REPO_ROOT/softconsole-workspace"

# Set up SoftConsole environment (toolchain, Java, Python on PATH)
export PATH="$SC_INSTALL_DIR/riscv-unknown-elf-gcc/bin:$SC_INSTALL_DIR/arm-none-eabi-gcc/bin:$PATH"
export JAVA_HOME="$SC_INSTALL_DIR/eclipse/jre/"
export PATH="$SC_INSTALL_DIR/python3/bin:$SC_INSTALL_DIR/eclipse/jre/bin:$PATH"
export PYTHONPATH="$SC_INSTALL_DIR/python3"

# Auto-detect the project directory
PROJECT_DIR=$(find "$REPO_ROOT" -maxdepth 2 -name ".project" \
    -not -path "*/softconsole-workspace/*" \
    -not -path "*/build/*" \
    -printf "%h\n" 2>/dev/null | head -1)

if [ -z "$PROJECT_DIR" ] || [ ! -f "$PROJECT_DIR/.project" ]; then
    echo "ERROR: No directory with a .project file found in $REPO_ROOT"
    exit 1
fi

PROJECT_NAME=$(basename "$PROJECT_DIR")

# Parse arguments
BUILD_REGEX=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --build)
            BUILD_REGEX="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--build <CONFIG_REGEX>]"
            exit 1
            ;;
    esac
done

echo "=== Eclipse Workspace Setup ==="
echo "Workspace: $WORKSPACE"
echo "Project:   $PROJECT_DIR ($PROJECT_NAME)"

# Create workspace dir and symlink if needed
mkdir -p "$WORKSPACE"
if [ ! -e "$WORKSPACE/$PROJECT_NAME" ]; then
    ln -sf "../$PROJECT_NAME" "$WORKSPACE/$PROJECT_NAME"
    echo "Created symlink: $WORKSPACE/$PROJECT_NAME -> ../$PROJECT_NAME"
fi

# Step 1: Import project into workspace
echo ""
echo "--- Importing project into workspace ---"
"$ECLIPSE" --launcher.suppressErrors -nosplash \
    -application org.eclipse.cdt.managedbuilder.core.headlessbuild \
    -data "$WORKSPACE" \
    -importAll "$PROJECT_DIR"

IMPORT_RC=$?
if [ $IMPORT_RC -ne 0 ]; then
    echo "WARNING: Import returned exit code $IMPORT_RC (may still be usable)"
fi

# Step 2: Build (optional)
if [ -n "$BUILD_REGEX" ]; then
    echo ""
    echo "--- Building: $BUILD_REGEX ---"
    "$ECLIPSE" --launcher.suppressErrors -nosplash \
        -application org.eclipse.cdt.managedbuilder.core.headlessbuild \
        -data "$WORKSPACE" \
        -cleanBuild "$BUILD_REGEX"

    BUILD_RC=$?
    if [ $BUILD_RC -ne 0 ]; then
        echo "ERROR: Build failed with exit code $BUILD_RC"
        exit $BUILD_RC
    fi
    echo "Build complete."
fi

echo ""
echo "=== Done ==="
echo "To open in SoftConsole: File > Switch Workspace > $WORKSPACE"
