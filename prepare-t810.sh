#!/usr/bin/env bash
# Prépare l'arbre LineageOS 24.0 pour le Galaxy Tab S2 9.7 Wi-Fi (SM-T810, gts210wifi).
#
# 1. Applique la série de rINanDO (gts210wifi-patches/LOS-24.0) avec le correctif
#    rebasé de programista-zacny (rinando-fixes).
# 2. Applique les patchs du portage T815 (gts210ltexx-patches) utiles à un modèle
#    Wi-Fi : tout sauf la pile modem / RIL / LTE.
# 3. Active dans le defconfig du T810 les options noyau introduites par ces patchs.
#
# Usage : ./prepare-t810.sh [--rinando-only]
# Variables : ANDROID_DIR (défaut ~/android), LINEAGE_ROOT (défaut $ANDROID_DIR/lineage)

set -uo pipefail

ANDROID_DIR="${ANDROID_DIR:-$HOME/android}"
LINEAGE_ROOT="${LINEAGE_ROOT:-$ANDROID_DIR/lineage}"
RINANDO="$ANDROID_DIR/gts210wifi-patches"
T815="$ANDROID_DIR/gts210ltexx-patches"
LOG_DIR="$ANDROID_DIR/logs/prepare-$(date +%Y%m%d-%H%M%S)"
RINANDO_ONLY=0
[[ "${1:-}" == "--rinando-only" ]] && RINANDO_ONLY=1

# Patchs T815 exclus : spécifiques au modem LTE (le T810 n'en a pas)
EXCLUDE_DIRS=(hardware_lineage_interfaces hardware_ril hardware_samsung system_netd)
EXCLUDE_FILES=(0023-modem_v1-arm-the-CP-to-AP-interrupts-for-wake-up-only-while-CP-runs.patch)

# Séries de patchs amont, figées sur les commits testés (build du 2026-11-30)
RINANDO_URL="https://github.com/rINanDO/gts210wifi-patches"
RINANDO_REV="cc3b029d2f501c37f2d55643ac373cfacaa67b12"
T815_URL="https://github.com/programista-zacny/gts210ltexx-patches"
T815_REV="1ddf6d0d5a3918f097012e94251dd5ffd2374631"
for spec in "$RINANDO|$RINANDO_URL|$RINANDO_REV" "$T815|$T815_URL|$T815_REV"; do
  IFS='|' read -r dir url rev <<<"$spec"
  [[ -d "$dir/.git" ]] || git clone -q "$url" "$dir"
  git -C "$dir" fetch -q origin "$rev" 2>/dev/null || true
  git -C "$dir" -c advice.detachedHead=false checkout -q "$rev" 2>/dev/null \
    || echo "[!] $dir : commit $rev indisponible, branche actuelle conservée"
done

mkdir -p "$LOG_DIR"
log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
ok()   { printf '  \033[1;32m[OK]\033[0m %s\n' "$*"; }
skip() { printf '  \033[1;33m[--]\033[0m %s\n' "$*"; }
fail() { printf '  \033[1;31m[KO]\033[0m %s\n' "$*"; FAILED+=("$*"); }
FAILED=()

in_list() { local x="$1"; shift; for e in "$@"; do [[ "$e" == "$x" ]] && return 0; done; return 1; }

# Un patch est-il déjà présent ? (même sujet dans les 300 derniers commits)
already_applied() {
  local repo="$1" patch="$2" subject
  # Sujet éventuellement replié sur plusieurs lignes (en-tête mail)
  subject=$(awk '/^Subject: /{s=substr($0,10); f=1; next} f&&/^[ \t]/{sub(/^[ \t]+/," "); s=s $0; next} f{exit} END{print s}' "$patch" \
            | sed 's/^\[PATCH[^]]*\] //')
  [[ -n "$subject" ]] && git -C "$repo" log -300 --format=%s | grep -qxF -- "$subject"
}

is_mbox() { head -1 "$1" | grep -q '^From [0-9a-f]\{40\} '; }

apply_one() {
  local repo="$1" patch="$2" name rlog; name=$(basename "$patch")
  rlog="$LOG_DIR/$(echo "${repo#$LINEAGE_ROOT/}" | tr / _).log"
  if is_mbox "$patch"; then
    if already_applied "$repo" "$patch"; then skip "$name (déjà présent)"; return 0; fi
    if git -C "$repo" am --3way --keep-cr "$patch" >>"$rlog" 2>&1; then ok "$name"; return 0; fi
    git -C "$repo" am --abort >/dev/null 2>&1
  else
    # Diff brut (sans en-tête mail) : git apply puis commit
    if git -C "$repo" apply --reverse --check "$patch" >/dev/null 2>&1; then
      skip "$name (déjà présent)"; return 0
    fi
    if git -C "$repo" apply --3way --index "$patch" >>"$rlog" 2>&1; then
      git -C "$repo" commit -q -m "gts210ltexx-patches: ${name%.patch}" >>"$rlog" 2>&1
      ok "$name (diff brut)"; return 0
    fi
    git -C "$repo" reset -q --hard HEAD >/dev/null 2>&1
  fi
  fail "${repo#$LINEAGE_ROOT/}/$name (voir $rlog)"
}

# --- 1. Série rINanDO --------------------------------------------------------------
log "Série rINanDO LOS-24.0 ($(git -C "$RINANDO" log -1 --format='%h %cd' --date=short))"
MARKER="$LINEAGE_ROOT/.rinando-applied"
if [[ -f "$MARKER" ]]; then
  skip "déjà appliquée le $(cat "$MARKER") (supprimer $MARKER après un revert.sh pour la réappliquer)"
  : > "$LOG_DIR/rinando-apply.log"
else
  cp -r "$T815/rinando-fixes/LOS-24.0/." "$RINANDO/LOS-24.0/"
  git -C "$RINANDO" status --short | sed 's/^/  modifié : /'
  "$RINANDO/LOS-24.0/apply.sh" "$LINEAGE_ROOT" 2>&1 | tee "$LOG_DIR/rinando-apply.log"
  grep -q '0 failed' "$LOG_DIR/rinando-apply.log" && date '+%F %T' > "$MARKER"
fi

(( RINANDO_ONLY )) && { log "Mode --rinando-only : arrêt ici."; exit 0; }

# --- 2. Patchs du portage T815 -----------------------------------------------------
log "Patchs T815 utiles au T810 ($(git -C "$T815" log -1 --format='%h %cd' --date=short))"
for dir in "$T815"/patches/*/; do
  d=$(basename "$dir")
  target=$(cat "$dir/TARGET")
  if in_list "$d" "${EXCLUDE_DIRS[@]}"; then skip "$d -> $target (LTE uniquement)"; continue; fi
  repo="$LINEAGE_ROOT/$target"
  [[ -d "$repo" ]] || { fail "$target introuvable"; continue; }
  echo " $d -> $target"
  for p in "$dir"/*.patch; do
    in_list "$(basename "$p")" "${EXCLUDE_FILES[@]}" && { skip "$(basename "$p") (modem)"; continue; }
    apply_one "$repo" "$p"
  done
done

# --- 2b. Patchs propres au portage T810 (dossier patches-t810/ à côté de ce script) ---------
T810_PATCHES="$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")/patches-t810"
if [[ -d "$T810_PATCHES" ]]; then
  log "Patchs propres au T810"
  for dir in "$T810_PATCHES"/*/; do
    target=$(cat "$dir/TARGET"); repo="$LINEAGE_ROOT/$target"
    [[ -d "$repo" ]] || { fail "$target introuvable"; continue; }
    echo " $(basename "$dir") -> $target"
    for p in "$dir"/*.patch; do apply_one "$repo" "$p"; done
  done
fi

# --- 3. Options noyau pour le T810 ---------------------------------------------------
log "Options noyau dans le defconfig du T810"
KDIR="$LINEAGE_ROOT/kernel/samsung/universal5433"
DEFCONFIG=$(grep -h '^TARGET_KERNEL_CONFIG' "$LINEAGE_ROOT"/device/samsung/gts210wifi/BoardConfig.mk \
            "$LINEAGE_ROOT"/device/samsung/gts2-common/BoardConfigCommon.mk 2>/dev/null \
            | head -1 | sed 's/.*:= *//')
DEFCONFIG_PATH="$KDIR/arch/arm/configs/$DEFCONFIG"
echo "  defconfig : ${DEFCONFIG:-?}"
if [[ -f "$DEFCONFIG_PATH" ]]; then
  # Options que les patchs T815 ajoutent et que le defconfig T815 active
  for opt in CONFIG_PIDFD CONFIG_BCMDHD_SCHED_SCAN; do
    if grep -q "^$opt=y" "$T815/kernel/lineage_gts210ltexx_defconfig"; then
      if grep -q "^$opt=y" "$DEFCONFIG_PATH"; then skip "$opt déjà actif"
      else sed -i "/^# $opt is not set/d" "$DEFCONFIG_PATH"; echo "$opt=y" >> "$DEFCONFIG_PATH"; ok "$opt=y"; fi
    else
      skip "$opt absent du defconfig T815, laissé tel quel"
    fi
  done
  log "Autres différences de defconfig T815 / T810 (à examiner)"
  diff <(grep '^CONFIG_' "$T815/kernel/lineage_gts210ltexx_defconfig" | sort) \
       <(grep '^CONFIG_' "$DEFCONFIG_PATH" | sort) > "$LOG_DIR/defconfig.diff"
  echo "  $(grep -c '^<' "$LOG_DIR/defconfig.diff") options seulement côté T815, $(grep -c '^>' "$LOG_DIR/defconfig.diff") seulement côté T810 -> $LOG_DIR/defconfig.diff"
else
  fail "defconfig introuvable : $DEFCONFIG_PATH"
fi

# --- 4. Améliorations de l'arbre device T815 reportées sur le T810 ---------------------------
# Hors modem/LTE, vibreur (absent du T810), serveur OTA et Aurora Store du T815.
log "Report des améliorations de l'arbre device T815 vers gts210wifi"
DEV="$LINEAGE_ROOT/device/samsung/gts210wifi"
SRC="$T815/device/gts210ltexx"
PORT_TAG="# --- Repris de gts210ltexx-patches (portage T815) ---"
if grep -qF "$PORT_TAG" "$DEV/device.mk"; then
  skip "déjà fait"
else
  mkdir -p "$DEV/rootdir/etc" "$DEV/sepolicy/vendor" "$DEV/rro/WifiOverlay/res/values"
  # init : cpusets, read-ahead eMMC, chemin firmware (évite les réveils qui bloquaient la veille)
  sed 's/gts210ltexx/gts210wifi/g' "$SRC/rootdir/etc/init.gts210ltexx.rc" > "$DEV/rootdir/etc/init.gts210wifi.rc"
  # recovery : gadget USB legacy -> adb et sideload en recovery
  cp "$SRC/rootdir/etc/init.recovery.universal5433.rc" "$DEV/rootdir/etc/"
  # SELinux complémentaire (sysfs genfscon du patch noyau 0013, widevine, tmpfs aconfig, vulkan)
  cp "$SRC"/sepolicy/vendor/* "$DEV/sepolicy/vendor/"
  # RRO Wi-Fi : PNO (reconnexion Wi-Fi écran éteint)
  sed 's/WifiOverlayGts210ltexx/WifiOverlayGts210wifi/; s/gts210ltexx/gts210wifi/g' \
      "$SRC/rro/WifiOverlay/Android.bp" > "$DEV/rro/WifiOverlay/Android.bp"
  sed 's/gts210ltexx/gts210wifi/g' "$SRC/rro/WifiOverlay/AndroidManifest.xml" > "$DEV/rro/WifiOverlay/AndroidManifest.xml"
  cp "$SRC/rro/WifiOverlay/res/values/config.xml" "$DEV/rro/WifiOverlay/res/values/"

  # device.mk : insertion avant l'appel aux blobs propriétaires
  BLOCK=$(cat <<'EOF'
# --- Repris de gts210ltexx-patches (portage T815) ---
# Bluetooth audio (A2DP)
PRODUCT_PACKAGES += \
    android.hardware.bluetooth.audio-impl
PRODUCT_COPY_FILES += \
    frameworks/av/services/audiopolicy/config/bluetooth_audio_policy_configuration_7_0.xml:$(TARGET_COPY_OUT_VENDOR)/etc/bluetooth_audio_policy_configuration.xml

# Décodage vidéo matériel (AVC, HEVC, VP8 compilés depuis les sources, MPEG-4 en blob)
PRODUCT_PACKAGES += \
    libExynosOMX_Resourcemanager \
    libOMX.Exynos.AVC.Decoder \
    libOMX.Exynos.HEVC.Decoder \
    libOMX.Exynos.VP8.Decoder
PRODUCT_COPY_FILES += \
    vendor/samsung/gts2-common/proprietary/system/lib/omx/libOMX.Exynos.MPEG4.Decoder.so:$(TARGET_COPY_OUT_VENDOR)/lib/omx/libOMX.Exynos.MPEG4.Decoder.so

# Wi-Fi PNO (scan en arrière-plan, nécessite CONFIG_BCMDHD_SCHED_SCAN)
PRODUCT_PACKAGES += \
    WifiOverlayGts210wifi

# init : cpusets, read-ahead, chemin firmware ; recovery : adb
PRODUCT_COPY_FILES += \
    device/samsung/gts210wifi/rootdir/etc/init.gts210wifi.rc:$(TARGET_COPY_OUT_VENDOR)/etc/init/init.gts210wifi.rc \
    device/samsung/gts210wifi/rootdir/etc/init.recovery.universal5433.rc:$(TARGET_COPY_OUT_RECOVERY)/root/init.recovery.universal5433.rc

# Tas ART limité à 384m : en 32 bits le collecteur CC réserve deux fois le tas maximal
PRODUCT_VENDOR_PROPERTIES += \
    dalvik.vm.heapsize=384m \
    dalvik.vm.heaptargetutilization=0.75 \
    dalvik.vm.heapminfree=512k \
    dalvik.vm.heapmaxfree=8m
# --- fin des reprises T815 ---

EOF
)
  BLOCK_FILE=$(mktemp); printf '%s\n\n' "$BLOCK" > "$BLOCK_FILE"
  # Lecture du bloc depuis un fichier : awk -v interpréterait les « \ » de fin de ligne
  awk -v bf="$BLOCK_FILE" '/^# call the proprietary setup/ && !done {while ((getline l < bf) > 0) print l; done=1} {print}' \
      "$DEV/device.mk" > "$DEV/device.mk.new" && mv "$DEV/device.mk.new" "$DEV/device.mk"
  rm -f "$BLOCK_FILE"
  grep -qF "$PORT_TAG" "$DEV/device.mk" || fail "insertion dans device.mk ratée"

  # BoardConfig.mk : politique SELinux propre au T810
  printf '\n%s\nBOARD_VENDOR_SEPOLICY_DIRS += device/samsung/gts210wifi/sepolicy/vendor\n' "$PORT_TAG" >> "$DEV/BoardConfig.mk"

  git -C "$DEV" add -A
  git -C "$DEV" commit -q -m "gts210wifi: reprise des améliorations du portage T815 (gts210ltexx-patches)

cpusets, read-ahead et chemin firmware (init), adb en recovery, A2DP,
décodeurs OMX, RRO Wi-Fi PNO, tas ART 384m, compléments SELinux." && ok "commit dans device/samsung/gts210wifi"
fi

# Noyau : cpusets (réparés par les patchs 0015-0018, utilisés par init.gts210wifi.rc)
if [[ -f "$DEFCONFIG_PATH" ]]; then
  changed=0
  for opt in CONFIG_CPUSETS CONFIG_PROC_PID_CPUSET; do
    if grep -q "^$opt=y" "$DEFCONFIG_PATH"; then skip "$opt déjà actif"
    else sed -i "/^# $opt is not set/d" "$DEFCONFIG_PATH"; echo "$opt=y" >> "$DEFCONFIG_PATH"; ok "$opt=y"; changed=1; fi
  done
  if ! git -C "$KDIR" diff --quiet; then
    git -C "$KDIR" commit -q -am "lineage_gts210wifi_defconfig: PIDFD, BCMDHD_SCHED_SCAN, CPUSETS (portage T815)" \
      && ok "commit du defconfig"
  fi
fi

# --- Bilan ------------------------------------------------------------------------------
log "Bilan"
if (( ${#FAILED[@]} )); then
  printf '  %d échec(s) :\n' "${#FAILED[@]}"; printf '   - %s\n' "${FAILED[@]}"
else
  echo "  Tous les patchs ont été appliqués ou étaient déjà présents."
fi
grep -E 'FAIL|fail|KO' "$LOG_DIR/rinando-apply.log" | head -20
echo "  Journaux : $LOG_DIR"
