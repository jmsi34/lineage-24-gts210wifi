# LineageOS 24.0 (Android 17) — Samsung Galaxy Tab S2 9.7 Wi-Fi (SM-T810)

Portage **non officiel** de LineageOS 24.0 (Android 17) pour la Galaxy Tab S2 9.7" Wi-Fi
(`gts210wifi`, Exynos 5433, noyau 3.10), avec la procédure complète : installation pas à pas,
GApps, et reconstruction depuis les sources.

> *English summary: unofficial LineageOS 24.0 (Android 17) build for the Galaxy Tab S2 9.7 Wi-Fi
> (SM-T810). Prebuilt ROM + recovery in [Releases](https://github.com/jmsi34/lineage-24-gts210wifi/releases/latest). Install guide:
> [docs/INSTALL.md](docs/INSTALL.md) (French). MindTheGapps 17 needs the
> [GmsCore EROFS fix](docs/GAPPS.md) on this 3.10 kernel.*

## État

Testé sur une SM-T810 (bootloader T810XXU2DRH1, Android 7.0 Samsung avant flash).

| Fonction | État |
|---|---|
| Démarrage, interface, fluidité | ✅ GPU Mali-T760 accéléré (OpenGL ES 3.2), 2048×1536 |
| Wi-Fi | ✅ testé en 2,4 GHz (802.11n) |
| Bluetooth | ✅ s'active (appairage à confirmer) |
| Son (haut-parleurs) | ✅ |
| Caméras avant / arrière, photo | ✅ |
| Capteurs (accéléromètre, gyroscope, boussole, luminosité) | ✅ |
| Lecteur d'empreinte | ✅ détecté |
| Carte microSD, charge USB | ✅ |
| GPS | ✅ s'active (fix à confirmer) |
| SELinux | ✅ Enforcing |
| Services Google (MindTheGapps 17) | ✅ avec le [correctif GmsCore EROFS](docs/GAPPS.md) |
| Enregistrement vidéo | ⚠️ encodeur logiciel |
| Veille prolongée / autonomie | ❓ non mesuré |

## Téléchargements

| Quoi | Où |
|---|---|
| ROM, recovery (Odin / Heimdall), correctif GApps | [Releases](https://github.com/jmsi34/lineage-24-gts210wifi/releases/latest) |
| MindTheGapps 17.0.0 **arm** (optionnel) | [MindTheGapps-17.0.0-arm](https://github.com/MindTheGapps/17.0.0-arm/releases) |
| Firmware Samsung (Android 7.0) si la tablette est encore en 5.x / 6.x | Mise à jour OTA / Smart Switch, ou [Bifrost](https://github.com/zacharee/SamloaderKotlin/releases) |
| Pilotes USB Samsung (Windows) | [developer.samsung.com/android-usb-driver](https://developer.samsung.com/android-usb-driver) |
| adb (Android Platform Tools) | [developer.android.com/tools/releases/platform-tools](https://developer.android.com/tools/releases/platform-tools) |
| Outil de flash | Odin 3.13 / 3.14.1 (Windows, non officiel, voir [INSTALL](docs/INSTALL.md#outils)) ou [Heimdall](https://github.com/Benjamin-Dobell/Heimdall) (libre) |

## Documentation

- **[Installer la ROM](docs/INSTALL.md)** — firmware, recovery, ROM, GApps, premier démarrage.
- **[GApps et le correctif GmsCore EROFS](docs/GAPPS.md)** — pourquoi MindTheGapps bloque sur « Un instant… » et comment le corriger.
- **[Compiler depuis les sources](docs/BUILD.md)** — serveur, synchronisation, patchs, build (même avec 7 Go de RAM).
- **[Dépannage et problèmes connus](docs/DEPANNAGE.md)**

## Contenu du dépôt

| Chemin | Rôle |
|---|---|
| `setup-serveur.sh` | Prépare un serveur Ubuntu (paquets, repo, swap, ccache) et synchronise les sources |
| `manifests/exynos5433-24.0.xml` | Manifeste local : arbres device, noyau, hardware et vendor de rINanDO |
| `prepare-t810.sh` | Applique les séries de patchs (rINanDO, portage T815) et ceux de `patches-t810/` |
| `patches-t810/` | Correctifs propres à ce portage (voir ci-dessous) |
| `build-t810.sh` | Lance la compilation (`m bacon`) avec les réglages mémoire nécessaires |
| `make-release.sh` | Produit le recovery Odin `.tar.md5`, le zip de correctif GApps et les sommes SHA-256 |
| `gapps-erofs-fix/` | Sources du zip de correctif GmsCore EROFS (script uniquement, aucun fichier Google) |

### Correctifs de ce portage (`patches-t810/`)

| Dépôt | Correctif | Pourquoi |
|---|---|---|
| `device/samsung/gts210wifi` | mke2fs.conf dans le recovery | Sans lui, « Format data » créait un ext4 (`metadata_csum_seed`, `orphan_file`) que le noyau 3.10 refuse de monter |
| `device/samsung/gts210wifi` | adb sans clé dans le recovery | Le bootloader Samsung ne signale jamais « déverrouillé » : `adb sideload` répondait « unauthorized » |
| `device/samsung/gts210wifi` | fsck.erofs dans le recovery | Nécessaire au correctif GApps |
| `packages/modules/adb` | respecter `ro.adb.secure.recovery=0` | Pendant du correctif adb ci-dessus (recovery uniquement) |
| `build/soong` | tas de 8 Go pour metalava | Évite un OutOfMemoryError sur une machine à 7 Go de RAM |
| `kernel/samsung/universal5433` | répertoires d'objets kbuild | Compilation du noyau 3.10 hors arbre (`O=`) |

## Crédits

- [rINanDO](https://github.com/rINanDO) — arbres device, noyau, hardware et vendor Exynos 5433, série [gts210wifi-patches](https://github.com/rINanDO/gts210wifi-patches).
- [programista-zacny](https://github.com/programista-zacny) — portage 24.0 du T815, [gts210ltexx-patches](https://github.com/programista-zacny/gts210ltexx-patches).
- [LineageOS](https://lineageos.org) et [MindTheGapps](https://github.com/MindTheGapps).

## Avertissement

Build non officiel, fourni sans garantie. Flasher une ROM efface les données de la tablette et
peut la rendre inutilisable en cas d'erreur. Un retour à la ROM Samsung reste possible avec le
firmware officiel et Odin.

Les scripts et la documentation de ce dépôt sont sous licence MIT ([LICENSE](LICENSE)). Les
patchs conservent la licence du projet qu'ils modifient (Apache 2.0 pour AOSP / LineageOS,
GPL v2 pour le noyau). Les sources du noyau sont celles de
[rINanDO/android_kernel_samsung_universal5433](https://github.com/rINanDO/android_kernel_samsung_universal5433)
(branche `lineage-24.0`) avec les patchs listés ici et dans les séries amont.
