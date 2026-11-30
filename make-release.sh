#!/usr/bin/env bash
# Rassemble les fichiers à publier après un build réussi :
#   lineage-24.0-AAAAMMJJ-UNOFFICIAL-gts210wifi.zip   ROM (adb sideload)
#   recovery.img                                      Lineage Recovery (Heimdall)
#   lineage-recovery-gts210wifi.tar.md5               même recovery pour Odin (slot AP)
#   gapps-erofs-fix.zip                               correction GmsCore pour MindTheGapps 17
#   SHA256SUMS
# Usage : ./make-release.sh [dossier de sortie]   (défaut : ~/android/release)
# Variables : LINEAGE_ROOT (défaut ~/android/lineage)

set -euo pipefail
LINEAGE_ROOT="${LINEAGE_ROOT:-$HOME/android/lineage}"
OUT="$LINEAGE_ROOT/out/target/product/gts210wifi"
DEST="${1:-$HOME/android/release}"
SCRIPT_DIR="$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")"

# Le plus récent par date dans le nom (out/ peut garder d'anciens noms liés au même fichier)
ROM=$(ls "$OUT"/lineage-24.0-*-UNOFFICIAL-gts210wifi.zip | sort | tail -1)
[[ -f "$ROM" && -f "$OUT/recovery.img" ]] || { echo "Build introuvable dans $OUT" >&2; exit 1; }

# Le recovery publié ne doit contenir aucune clé adb personnelle
if [[ -s "$OUT/recovery/root/system/product/etc/security/adb_keys" ]]; then
  echo "recovery/root contient une clé adb : refus de publier (vendor/extra ?)" >&2; exit 1
fi

mkdir -p "$DEST"
rm -f "$DEST"/*.zip "$DEST"/*.tar.md5 "$DEST"/recovery.img "$DEST"/SHA256SUMS
cp "$ROM" "$OUT/recovery.img" "$DEST/"
cd "$DEST"

# Odin : archive tar ustar suivie de sa somme md5 (format .tar.md5 de Samsung)
tar -H ustar -cf lineage-recovery-gts210wifi.tar recovery.img
md5sum -t lineage-recovery-gts210wifi.tar >> lineage-recovery-gts210wifi.tar
mv lineage-recovery-gts210wifi.tar lineage-recovery-gts210wifi.tar.md5

# Zip de correction GApps (scripts uniquement, aucun fichier Google)
(cd "$SCRIPT_DIR/gapps-erofs-fix" && zip -q -r -X "$DEST/gapps-erofs-fix.zip" META-INF addon.d)

sha256sum ./*.zip ./*.tar.md5 recovery.img | sed 's# \./# #' > SHA256SUMS
cat SHA256SUMS
