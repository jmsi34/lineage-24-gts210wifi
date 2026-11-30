# Dépannage et problèmes connus

## Pendant l'installation

**Odin reste sur « FAIL » / la tablette n'apparaît pas dans Odin**
Installer les pilotes USB Samsung, fermer Smart Switch (il garde la tablette), changer de câble ou
de port (éviter les hubs).

**Après Odin, la tablette démarre sur Android Samsung**
Le recovery Samsung a été restauré au démarrage. Refaire le flash avec « Auto Reboot » décoché et
enchaîner directement *Volume bas + Home + Power* → *Volume haut + Home + Power*.

**Erreurs de montage de `/cache` ou `/data` dans le recovery** (`Failed to mount … Invalid argument`)
Le recovery utilisé n'est pas celui de ce portage, ou un recovery plus ancien a formaté les
partitions. Flasher le `.tar.md5` des Releases, puis *Factory reset → Format data*.

**`adb sideload` : « unauthorized » ou rien dans `adb devices`**
Vérifier qu'on est bien dans *Apply update → Apply from ADB*. Le recovery de ce portage n'exige
pas de clé adb : un « unauthorized » signifie que c'est un ancien recovery. Sous Windows, vérifier
dans le Gestionnaire de périphériques que la tablette est reconnue (pilotes Samsung).

**La carte microSD n'apparaît pas dans « Choose from SD card »**
Utiliser `adb sideload`, ou une carte formatée en FAT32 / exFAT.

## Au démarrage

**Bloqué sur « Un instant… » à la fin de la configuration**
GApps installées sans le correctif : voir [GAPPS.md](GAPPS.md).

**Bootloop ou écran figé plus de 20 minutes**
Maintenir *Volume haut + Home + Power* pour revenir au recovery, *Apply update → Apply from ADB*
(ce mode donne un shell root), puis récupérer les journaux :

```powershell
adb shell "mount /data; ls /data/system/dropbox"
adb pull /data/system/dropbox dropbox
adb pull /sys/fs/pstore pstore
```

Les fichiers `system_app_crash@*`, `system_server_crash@*` et `SYSTEM_LAST_KMSG@*.gz` décrivent
la cause. À joindre à toute demande d'aide.

## Problèmes connus

- **Encodage vidéo** (enregistrement d'écran, caméra en vidéo) : encodeur logiciel `c2.android`,
  pas l'encodeur matériel Exynos.
- **Avertissement « connexion lente » dans l'assistant** alors que le Wi-Fi fonctionne : sans
  conséquence.
- **Google TTS** peut planter une fois au premier démarrage (« Cannot access credential-protected
  data from direct boot ») : bug de l'appli, sans conséquence.
- **Débogage root indisponible** : LineageOS met `ro.debuggable=0` en userdebug. Le recovery donne
  un shell root via *Apply from ADB*.
- **Compteurs batterie** : le fuel gauge SM5703 ne remonte ni la capacité restante ni le nombre de
  cycles à Android (« Charge counter: 0 »). Les applis de santé batterie affichent des estimations.

## Batterie : lire l'usure enregistrée par Samsung

Les compteurs tenus par la ROM Samsung restent dans la partition EFS. Depuis le recovery
(*Apply update → Apply from ADB*) :

```powershell
adb shell 'mount /efs; cd /efs/FactoryApp; for f in asoc batt_discharge_level batt_cable_count; do echo $f=$(cat $f); done'
```

- `batt_discharge_level` : décharge cumulée en % → divisé par 100 = cycles complets équivalents ;
- `batt_cable_count` : nombre de branchements du chargeur ;
- `asoc` : estimation Samsung de la capacité restante en % (rarement mise à jour, peu fiable).
