#!/bin/bash
# Exports the game and packs it into build/SabotSimulator_Setup_v<version>.exe. From Git Bash: bash source/installer/build.sh
# The version is config/version in project.godot.
set -e
cd "$(dirname "$0")/../.."
G="${GODOT:-$(cygpath -u "$LOCALAPPDATA")/Programs/Godot/Godot_v4.8-stable_win64_console.exe}"
ISCC="${ISCC:-$(cygpath -u "$LOCALAPPDATA")/Programs/Inno Setup 6/ISCC.exe}"
V="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' project.godot)"; [ -n "$V" ]
sed -i "s/^\(application\/\(file\|product\)_version=\).*/\1\"$V.0\"/" export_presets.cfg
"$G" --headless --path . --import > /dev/null 2>&1
rm -f build/SabotSimulator.exe      # a failed export must not pack the old one
"$G" --headless --path . --export-release Windows build/SabotSimulator.exe > build/export.log 2>&1 || true
grep ERROR build/export.log && exit 1
[ -s build/SabotSimulator.exe ]
MSYS2_ARG_CONV_EXCL='*' "$ISCC" /Qp "/DVersion=$V" source/installer/sabot.iss
ls -l "build/SabotSimulator_Setup_v$V.exe"
