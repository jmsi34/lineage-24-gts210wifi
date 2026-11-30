# Installer LineageOS 24.0 sur la Galaxy Tab S2 9.7 Wi-Fi (SM-T810)

> **Uniquement pour la SM-T810** (`gts210wifi`). Pas pour la T815 (LTE), la T813/T819 ni la 8".
> Vérifie le modèle au dos de la tablette ou dans *Paramètres → À propos*.

**Tout sera effacé.** Sauvegarde photos, documents, etc. avant de commencer.

## Sommaire

1. [Ce qu'il faut](#ce-quil-faut)
2. [Mettre la tablette sur Android 7.0](#1-mettre-la-tablette-sur-android-70)
3. [Flasher Lineage Recovery](#2-flasher-lineage-recovery)
4. [Installer la ROM](#3-installer-la-rom)
5. [Installer les GApps (optionnel)](#4-installer-les-gapps-optionnel)
6. [Premier démarrage](#5-premier-démarrage)
7. [Revenir à la ROM Samsung](#revenir-à-la-rom-samsung)

## Ce qu'il faut

### Fichiers de ce portage

Dans les [Releases](https://github.com/jmsi34/lineage-24-gts210wifi/releases/latest) :

| Fichier | Rôle |
|---|---|
| `lineage-recovery-gts210wifi.tar.md5` | Lineage Recovery pour **Odin** (slot AP) |
| `recovery.img` | Le même recovery pour **Heimdall** |
| `lineage-24.0-AAAAMMJJ-UNOFFICIAL-gts210wifi.zip` | La ROM, installée par `adb sideload` |
| `gapps-erofs-fix.zip` | Correctif indispensable si tu installes MindTheGapps (voir [GAPPS.md](GAPPS.md)) |
| `SHA256SUMS` | Sommes de contrôle |

Vérifier les fichiers téléchargés (PowerShell, dans le dossier des fichiers) :

```powershell
Get-FileHash -Algorithm SHA256 *.zip, *.md5, recovery.img
```

et comparer avec `SHA256SUMS`. Sous Linux / macOS : `sha256sum -c SHA256SUMS`.

### Outils

| Outil | Lien | Remarque |
|---|---|---|
| Pilotes USB Samsung (Windows) | [developer.samsung.com/android-usb-driver](https://developer.samsung.com/android-usb-driver) | Nécessaires pour Odin et adb |
| adb (Android Platform Tools) | [developer.android.com/tools/releases/platform-tools](https://developer.android.com/tools/releases/platform-tools) | Décompresser, ouvrir un terminal dans le dossier |
| Odin 3.13 ou 3.14.1 (Windows) | Fil « Odin » sur [XDA Developers](https://xdaforums.com) | Outil Samsung jamais publié officiellement. Éviter les « 3.14.4 » trouvées sur des sites de téléchargement : des développeurs XDA les ont signalées comme modifiées |
| ou Heimdall (Windows / Linux / macOS) | [github.com/Benjamin-Dobell/Heimdall](https://github.com/Benjamin-Dobell/Heimdall) | Libre. Sous Windows, installer le pilote WinUSB avec Zadig (fourni) |
| MindTheGapps 17.0.0 **arm** (optionnel) | [github.com/MindTheGapps/17.0.0-arm/releases](https://github.com/MindTheGapps/17.0.0-arm/releases) | Bien prendre **arm**, pas arm64 |

Et aussi : batterie > 50 %, un câble USB fiable (de préférence celui d'origine), un PC.

## 1. Mettre la tablette sur Android 7.0

Le bootloader doit être celui du dernier firmware Samsung (Android 7.0, **T810XXU2DRB1** ou plus
récent, par exemple **T810XXU2DRH1**). Une tablette restée en 5.0.2 ou 6.0 doit d'abord être mise à jour.

*Paramètres → À propos → Logiciel* indique la version actuelle.

**Méthode simple :** *Paramètres → À propos → Mise à jour logicielle*, à répéter jusqu'à Android 7.0.
Ou bien [Samsung Smart Switch](https://www.samsung.com/fr/support/owners/app/smart-switch) sur PC,
bouton « Mettre à jour » quand la tablette est branchée.

**Si aucune mise à jour n'est proposée :** télécharger le firmware officiel avec
[Bifrost](https://github.com/zacharee/SamloaderKotlin/releases) (modèle `SM-T810`, région de la
tablette, par exemple `XEF` pour la France, et le numéro de série visible dans *À propos*), puis le
flasher avec Odin : fichiers `BL`, `AP`, `CP` s'il existe et `CSC` (pas `HOME_CSC`) dans les cases
correspondantes. La région est indiquée dans *À propos → Infos logiciel → Version du service
fournisseur*.

Laisser la tablette démarrer une fois normalement sur Android 7.0.

**Avant de continuer :**
- Supprimer le compte Google de la tablette (*Paramètres → Comptes*), sinon le verrou FRP
  peut demander l'ancien compte après l'effacement.
- Il n'y a **pas** d'option « Déverrouillage OEM » sur ce modèle : c'est normal, Odin flashe directement.

## 2. Flasher Lineage Recovery

1. Tablette **éteinte**, maintenir **Volume bas + Home + Power** → écran d'avertissement →
   **Volume haut** pour entrer en mode Download.
2. Brancher la tablette au PC.
3. **Odin** : bouton **AP** → `lineage-recovery-gts210wifi.tar.md5`.
   Onglet *Options* : **décocher « Auto Reboot »**. Cliquer **Start**, attendre « PASS ».

   **Heimdall** :
   ```powershell
   heimdall flash --RECOVERY recovery.img --no-reboot
   ```
4. Sortir du mode Download **directement vers le recovery** :
   maintenir **Volume bas + Home + Power** jusqu'à ce que l'écran s'éteigne, puis basculer
   immédiatement sur **Volume haut + Home + Power** et maintenir jusqu'au logo.

   Si Android Samsung démarre à la place, il réécrit le recovery d'origine : recommencer l'étape 2.

## 3. Installer la ROM

Dans Lineage Recovery (navigation : volume haut/bas, validation : Power, ou tactile) :

1. **Factory reset → Format data / factory reset** → confirmer.
2. Retour → **Apply update → Apply from ADB**.
3. Sur le PC, dans le dossier contenant adb et la ROM :
   ```powershell
   adb sideload lineage-24.0-AAAAMMJJ-UNOFFICIAL-gts210wifi.zip
   ```
   Côté PC, l'affichage s'arrête parfois vers 47 % avec « Total xfer: 1.00x » : c'est normal,
   regarder l'écran de la tablette.

Si `adb devices` n'affiche rien : vérifier les pilotes Samsung, changer de câble ou de port USB.

## 4. Installer les GApps (optionnel)

Sans GApps la ROM fonctionne entièrement (pas de Play Store ni de services Google). Pour les
avoir, **les deux zips sont nécessaires, dans cet ordre, sans redémarrer entre les deux** :

1. Toujours dans le recovery, juste après la ROM : **Apply update → Apply from ADB**, puis :
   ```powershell
   adb sideload MindTheGapps-17.0.0-arm-AAAAMMJJ_HHMMSS.zip
   ```
   Accepter l'avertissement de signature (« Yes »).
2. À nouveau **Apply update → Apply from ADB**, puis :
   ```powershell
   adb sideload gapps-erofs-fix.zip
   ```
   Accepter l'avertissement de signature. Le recovery doit afficher
   « Terminé : PrebuiltGmsCoreVic.apk installé. »

> **Sans `gapps-erofs-fix.zip`, la configuration se bloque sur « Un instant… »** : MindTheGapps 17
> range les services Google Play dans un format (EROFS) que le noyau de la tablette ne sait pas lire.
> Explications : [GAPPS.md](GAPPS.md).

Les zips peuvent aussi être installés depuis une carte microSD (*Apply update → Choose from SD card*).

## 5. Premier démarrage

**Reboot system now.** Le premier démarrage dure **5 à 15 minutes** (logo Samsung puis animation
LineageOS) : ne pas interrompre.

Pendant l'assistant de configuration, un avertissement « connexion lente » peut apparaître alors
que le Wi-Fi fonctionne : on peut continuer, ou terminer la configuration hors ligne puis se
connecter ensuite.

### Activer le débogage USB (utile en cas de problème)

*Paramètres → À propos de la tablette* → taper 7 fois sur **Numéro de build**, puis
*Paramètres → Système → Options pour les développeurs* → **Débogage USB**.

### Installer un APK téléchargé

Ouvrir l'APK depuis *Fichiers → ☰ → SM-T810 → Download* plutôt que depuis le raccourci
« Téléchargements » : certains sites envoient les APK comme « fichier binaire », et Android
propose alors « Ouvrir avec Google / Wallet » au lieu de l'installeur. Autoriser ensuite
« Installer des applis inconnues » pour *Fichiers*.

## Mettre à jour la ROM

Recovery → *Apply update → Apply from ADB* → `adb sideload` du nouveau zip **sans** Format data.
Les GApps et le correctif GmsCore sont conservés (scripts addon.d).

## Revenir à la ROM Samsung

Flasher le firmware officiel complet avec Odin (BL, AP, CP, CSC), comme à l'étape 1. Le
recovery Samsung revient avec lui.

## En cas de problème

Voir [DEPANNAGE.md](DEPANNAGE.md).
