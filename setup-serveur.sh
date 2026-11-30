#!/usr/bin/env bash
# Préparation d'un serveur Ubuntu (22.04 / 24.04) pour compiler LineageOS 24.0
# Usage :
#   ./setup-serveur.sh           -> installe les dépendances, repo, swap, ccache
#   ./setup-serveur.sh --sync    -> idem + init et synchronisation des sources (~100 Go)
# À lancer en tant qu'utilisateur normal disposant de sudo.

set -euo pipefail

LOS_BRANCH="lineage-24.0"
SCRIPT_DIR="$(dirname -- "$(readlink -f "${BASH_SOURCE[0]}")")"
SRC_DIR="${SRC_DIR:-$HOME/android/lineage}"
CCACHE_SIZE="${CCACHE_SIZE:-50G}"
DO_SYNC=0
[[ "${1:-}" == "--sync" ]] && DO_SYNC=1

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[!] %s\033[0m\n' "$*"; }

# --- 1. Vérifications de la machine -----------------------------------------
log "Vérification de la machine"
. /etc/os-release
echo "Système : $PRETTY_NAME"
[[ "$ID" == "ubuntu" || "$ID" == "debian" ]] || warn "Distribution non testée : $ID"

RAM_GB=$(awk '/MemTotal/ {printf "%d", $2/1024/1024}' /proc/meminfo)
CPUS=$(nproc)
mkdir -p "$SRC_DIR"
FREE_GB=$(df -BG --output=avail "$SRC_DIR" | tail -1 | tr -dc '0-9')
FS_TYPE=$(df --output=fstype "$SRC_DIR" | tail -1 | tr -d ' ')
echo "RAM : ${RAM_GB} Go | Coeurs : ${CPUS} | Libre sur $SRC_DIR : ${FREE_GB} Go (${FS_TYPE})"

(( FREE_GB < 250 )) && warn "Moins de 250 Go libres : la compilation risque d'échouer (300+ Go recommandés)."
(( RAM_GB < 16 ))  && warn "Moins de 16 Go de RAM : compilation très lente ou impossible."
[[ "$FS_TYPE" =~ ^(ext4|xfs|btrfs)$ ]] || warn "Système de fichiers $FS_TYPE : ext4 recommandé."

# --- 2. Paquets ---------------------------------------------------------------
log "Installation des paquets de build"
sudo apt-get update
# Paquets indispensables (noms stables entre versions d'Ubuntu)
sudo apt-get install -y \
  bc bison build-essential ccache curl flex git git-lfs gnupg gperf \
  libelf-dev libssl-dev libxml2-utils lz4 protobuf-compiler python-is-python3 \
  rsync squashfs-tools xsltproc zip unzip zlib1g-dev openssh-client tmux htop

# Paquets dont le nom varie selon la version d'Ubuntu : on les tente un par un
MISSING=()
for p in g++-multilib gcc-multilib lib32readline-dev lib32z1-dev libdw-dev \
         libgnutls28-dev libsdl1.2-dev libsdl1.2-compat-dev libxml2 libxml2-16 \
         lzop pngcrush schedtool imagemagick python3-protobuf \
         lib32ncurses5-dev libncurses5 libncurses5-dev libncurses-dev \
         lib32ncurses-dev libtinfo5 libtinfo6; do
  if sudo apt-get install -y "$p" >/dev/null 2>&1; then echo "  + $p"
  else echo "  - $p (indisponible, ignoré)"; MISSING+=("$p"); fi
done
(( ${#MISSING[@]} )) && warn "Paquets optionnels absents : ${MISSING[*]}"

git lfs install

# --- 3. Outil repo -------------------------------------------------------------
log "Installation de repo"
mkdir -p "$HOME/bin"
curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o "$HOME/bin/repo"
chmod a+x "$HOME/bin/repo"
grep -q 'HOME/bin' "$HOME/.profile" 2>/dev/null || echo 'export PATH="$HOME/bin:$PATH"' >> "$HOME/.profile"
export PATH="$HOME/bin:$PATH"

# --- 4. Identité git (obligatoire pour repo) ------------------------------------
if ! git config --global user.name >/dev/null; then
  git config --global user.name "LineageOS Builder"
  git config --global user.email "builder@localhost"
  warn "Identité git générique configurée (modifiable avec git config --global)."
fi

# --- 5. Swap : la compilation (notamment Metalava / R8) consomme énormément ----
# Avec 7 Go de RAM, le build de référence a utilisé ~80 Go de swap + zram : on vise RAM + swap ≈ 80 Go.
if (( RAM_GB < 32 )); then
  SWAP_GB=$(( 80 - RAM_GB ))
  if ! swapon --show | grep -q '/swapfile-build'; then
    log "Création d'un swap de ${SWAP_GB} Go (RAM < 32 Go)"
    sudo fallocate -l "${SWAP_GB}G" /swapfile-build
    sudo chmod 600 /swapfile-build
    sudo mkswap /swapfile-build
    sudo swapon /swapfile-build
    grep -q '/swapfile-build' /etc/fstab || echo '/swapfile-build none swap sw 0 0' | sudo tee -a /etc/fstab
  fi
fi

# --- 6. ccache ---------------------------------------------------------------------
log "Configuration de ccache (${CCACHE_SIZE})"
grep -q 'USE_CCACHE' "$HOME/.bashrc" 2>/dev/null || cat >> "$HOME/.bashrc" <<'EOF'

# LineageOS build
export USE_CCACHE=1
export CCACHE_EXEC=/usr/bin/ccache
export PATH="$HOME/bin:$PATH"
EOF
ccache -M "$CCACHE_SIZE"
ccache -o compression=true

# --- 7. Sources (optionnel) ----------------------------------------------------------
if (( DO_SYNC )); then
  log "Initialisation du manifeste $LOS_BRANCH dans $SRC_DIR"
  cd "$SRC_DIR"
  # --depth=1 : pas d'historique git -> économise ~80-100 Go
  repo init -u https://github.com/LineageOS/android.git -b "$LOS_BRANCH" \
            --git-lfs --depth=1 --no-clone-bundle

  # Note : sous Linux, repo exclut déjà le groupe "darwin" (prébuilts macOS).
  mkdir -p .repo/local_manifests
  # Arbres device / noyau / vendor du Tab S2 (rINanDO)
  cp "$SCRIPT_DIR/manifests/exynos5433-24.0.xml" .repo/local_manifests/

  log "Synchronisation des sources (long : plusieurs heures selon la connexion)"
  JOBS=$(( CPUS > 8 ? 8 : CPUS ))
  repo sync -c -j"$JOBS" --no-tags --no-clone-bundle --optimized-fetch --prune
fi

log "Terminé."
echo "RAM ${RAM_GB} Go, ${CPUS} coeurs, ${FREE_GB} Go libres, sources dans $SRC_DIR"
(( DO_SYNC )) || echo "Relancer avec --sync pour télécharger les sources LineageOS 24.0."
