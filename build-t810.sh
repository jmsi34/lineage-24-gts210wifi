#!/usr/bin/env bash
# Compile LineageOS 24.0 pour le Galaxy Tab S2 9.7 Wi-Fi (SM-T810, gts210wifi).
# Usage : ./build-t810.sh [cible]   (défaut : bacon = zip flashable)
# Variables : JOBS (défaut 3, adapté à 7 Go de RAM), LINEAGE_ROOT

set -uo pipefail
LINEAGE_ROOT="${LINEAGE_ROOT:-$HOME/android/lineage}"
JOBS="${JOBS:-3}"
TARGET="${1:-bacon}"
LOG="$HOME/android/logs/build-$(date +%Y%m%d-%H%M%S).log"
mkdir -p "$(dirname "$LOG")"
ln -sf "$LOG" "$HOME/android/logs/build-latest.log"

export USE_CCACHE=1 CCACHE_EXEC=/usr/bin/ccache
export PATH="$HOME/bin:$PATH"
# Les JVM sans -Xmx explicite (metalava…) prennent 25 % de la RAM par défaut (~1,8 Go
# ici) et tombent en OutOfMemoryError. Les outils qui passent leur propre -Xmx
# (javac, d8, r8) ne sont pas affectés : la ligne de commande l'emporte.
export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:--XX:MaxRAMPercentage=70}"
# soong_ui filtre l'environnement transmis à siso/ninja (liste blanche dans
# build/soong/ui/build/ninja.go) : sans ceci JAVA_TOOL_OPTIONS n'arrive jamais à java.
export ALLOW_NINJA_ENV=true

cd "$LINEAGE_ROOT"
{
  echo "=== $(date '+%F %T') début : cible $TARGET, -j$JOBS"
  free -h | head -3
  # shellcheck disable=SC1091
  source build/envsetup.sh
  breakfast gts210wifi || { echo "=== ÉCHEC breakfast"; exit 1; }
  m -j"$JOBS" "$TARGET"
  rc=$?
  echo "=== $(date '+%F %T') fin : code $rc"
  ls -la out/target/product/gts210wifi/*.zip 2>/dev/null
  exit $rc
} > "$LOG" 2>&1
