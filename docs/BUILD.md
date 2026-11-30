# Compiler LineageOS 24.0 pour la SM-T810

Les fichiers des [Releases](https://github.com/jmsi34/lineage-24-gts210wifi/releases/latest) sont produits exactement par cette procédure.

## Machine

| | Minimum testé | Confortable |
|---|---|---|
| Système | Ubuntu 24.04 (22.04 aussi) | idem |
| Disque | ~330 Go utilisés (sources `--depth=1` + `out/` + ccache) | 400 Go+, SSD |
| RAM | **7 Go** + ~80 Go de swap + zram | 32 Go+ |
| Durée | 1er build : ~12 h. Ensuite : ~2 h 30 dès qu'une config produit change, ~30 min sinon | 1er build : 2–4 h |

Avec peu de RAM, la plus grosse étape n'est pas la compilation mais **l'analyse Soong**
(`soong_build`) : environ 2 h à 7 Go, relancée à chaque modification de configuration produit
(`device.mk`, `PRODUCT_*`…).

## 1. Préparer le serveur et synchroniser les sources

```bash
mkdir -p ~/android && cd ~/android
git clone https://github.com/jmsi34/lineage-24-gts210wifi.git gts210wifi-lineage
cd gts210wifi-lineage
./setup-serveur.sh --sync
```

`setup-serveur.sh` :
- installe les paquets de build, `repo`, `git-lfs` ;
- crée un swap (`/swapfile-build`) pour atteindre RAM + swap ≈ 80 Go si la RAM fait moins de 32 Go ;
- configure ccache (50 Go) ;
- avec `--sync` : `repo init` de `lineage-24.0` (`--depth=1`), copie
  [`manifests/exynos5433-24.0.xml`](../manifests/exynos5433-24.0.xml) dans
  `.repo/local_manifests/` puis `repo sync` (~100 Go, plusieurs heures).

Le manifeste local ajoute les dépôts de [rINanDO](https://github.com/rINanDO) (branches
`lineage-24.0`) : `device/samsung/gts2-common`, `device/samsung/gts210wifi`,
`device/samsung_slsi/sepolicy`, `kernel/samsung/universal5433`, `hardware/samsung*`,
`vendor/samsung`, ainsi que le GCC 4.9 ARM retiré du manifeste principal mais indispensable
au noyau 3.10.

Conseillé avec peu de RAM : un zram en plus du swap.

```bash
sudo apt install zram-tools && echo -e "ALGO=zstd\nPERCENT=50\nPRIORITY=100" | sudo tee /etc/default/zramswap && sudo systemctl restart zramswap
```

## 2. Appliquer les patchs

```bash
cd ~/android/gts210wifi-lineage
./prepare-t810.sh
```

Dans l'ordre :

1. clone [rINanDO/gts210wifi-patches](https://github.com/rINanDO/gts210wifi-patches) et
   [programista-zacny/gts210ltexx-patches](https://github.com/programista-zacny/gts210ltexx-patches)
   dans `~/android/`, figés sur les commits testés (`RINANDO_REV`, `T815_REV` en tête du script) ;
2. applique la série LOS-24.0 de rINanDO, avec les correctifs rebasés du portage T815 (`rinando-fixes`) ;
3. applique les patchs du portage T815 utiles à un modèle Wi-Fi (tout sauf modem / RIL / LTE) ;
4. applique [`patches-t810/`](../patches-t810) (correctifs propres à ce portage, détail dans le
   [README](../README.md#correctifs-de-ce-portage-patches-t810)) ;
5. active dans `lineage_gts210wifi_defconfig` les options noyau nécessaires (`PIDFD`,
   `BCMDHD_SCHED_SCAN`, `CPUSETS`, `PROC_PID_CPUSET`) ;
6. reporte dans l'arbre `gts210wifi` les améliorations de l'arbre T815 (init, adb en recovery,
   A2DP, décodeurs OMX, Wi-Fi PNO, tas ART 384m, SELinux).

Le script est relançable : un patch déjà présent est ignoré. Il termine par un bilan des échecs
éventuels ; les journaux sont dans `~/android/logs/prepare-*`.

## 3. Compiler

```bash
cd ~/android/gts210wifi-lineage
./build-t810.sh            # = breakfast gts210wifi && m -j3 bacon
tail -f ~/android/logs/build-latest.log
```

Réglages intégrés au script, nécessaires avec 7 Go de RAM :
- `-j3` (variable `JOBS`) ;
- `JAVA_TOOL_OPTIONS=-XX:MaxRAMPercentage=70` et `ALLOW_NINJA_ENV=true` : sans
  `ALLOW_NINJA_ENV`, `soong_ui` filtre l'environnement passé à siso/ninja et la variable n'atteint
  jamais Java ;
- metalava reçoit en plus `-J-Xmx8g` via `patches-t810/build_soong` (son tas par défaut, 25 % de la
  RAM, provoquait un `OutOfMemoryError`).

Résultat : `out/target/product/gts210wifi/lineage-24.0-AAAAMMJJ-UNOFFICIAL-gts210wifi.zip` et
`recovery.img`.

## 4. Préparer les fichiers à publier

```bash
./make-release.sh          # -> ~/android/release/
```

Produit le zip de la ROM, `recovery.img`, `lineage-recovery-gts210wifi.tar.md5` (archive ustar +
md5, le format attendu par Odin), `gapps-erofs-fix.zip` et `SHA256SUMS`. Le script refuse de
continuer si le recovery contient une clé adb (voir ci-dessous).

## Clé adb personnelle (développement)

Le recovery de ce portage accepte adb sans clé. Pour des tests où l'on veut tout de même
pré-autoriser son PC dans le système, ne jamais modifier l'arbre device : utiliser
`vendor/extra/product.mk` (hérité automatiquement par `vendor/lineage/config/common.mk`) et ne
pas publier le build obtenu.

## Pièges rencontrés

| Symptôme | Cause | Correctif |
|---|---|---|
| `metalava` : `java.lang.OutOfMemoryError` | tas JVM par défaut = 25 % de la RAM | `patches-t810/build_soong` |
| `JAVA_TOOL_OPTIONS` sans effet | liste blanche d'environnement de soong_ui | `ALLOW_NINJA_ENV=true` |
| Recovery : « Format data » rend `/data` et `/cache` inmontables (`EINVAL`) | e2fsprogs 1.47 active `metadata_csum_seed` et `orphan_file`, inconnus du noyau 3.10, faute de `/etc/mke2fs.conf` dans le recovery | `patches-t810/device_gts210wifi/0001` |
| `adb sideload` : « unauthorized » | le bootloader Samsung ne signale jamais `verifiedbootstate=orange`, adbd du recovery exige une clé | `patches-t810/device_gts210wifi/0002` + `patches-t810/packages_modules_adb` |
| `mkdir .../recovery/root/product: file exists` | dans le recovery, `/product` est un lien vers `/system/product` | copier vers `recovery/root/system/product/...` |
| Assistant Google bloqué sur « Un instant… » | GmsCore dans un APEX EROFS, noyau sans EROFS | [GAPPS.md](GAPPS.md) |
| `soong_ui` introuvable par `pkill -f` depuis ssh | le motif correspond aussi à la commande ssh | `pkill -INT -x soong_ui` |
