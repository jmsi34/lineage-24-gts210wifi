# GApps sur la Tab S2 : le correctif GmsCore EROFS

## Le symptôme

Avec la ROM + MindTheGapps 17.0.0 arm seuls, la configuration se bloque à la fin sur
**« Un instant… »** (écran noir avant, parfois). Après redémarrage, même blocage. Le Play Store,
`partnersetup` et Google TTS plantent en boucle en arrière-plan :

```
java.lang.SecurityException: Failed to find provider com.google.android.gsf.gservices for user 0
```

## La cause

MindTheGapps 17 ne livre plus les services Google Play (`com.google.android.gms`, « GmsCore ») comme
une appli système classique, mais dans un **APEX** :

```
/system/product/apex/com.google.android.gmssystem.prodvic.apex
```

L'image contenue dans cet APEX (`apex_payload.img`) est au format **EROFS** (signature
`0xE0F5E1E2` à l'octet 1024). Au démarrage, `apexd` doit la monter. Or le noyau 3.10 de la Tab S2 ne
connaît pas EROFS (`/proc/filesystems` : ext4, f2fs, vfat… pas erofs). L'APEX n'est donc jamais
activé, `com.google.android.gms` n'apparaît jamais dans `pm list packages`, et l'assistant Google
attend indéfiniment les services Google Play.

Les APEX de la ROM elle-même sont compilés en ext4 et ne sont pas concernés.

Ce problème touche tous les appareils dont le noyau n'a pas `CONFIG_EROFS_FS` (noyaux < 5.4 en
pratique), pas seulement la Tab S2.

## Le correctif

Le contenu de l'APEX est simple :

```
priv-app/PrebuiltGmsCoreVic@<version>/PrebuiltGmsCoreVic.apk     (≈ 200 Mo, armeabi-v7a)
etc/permissions/privapp_allowlist_com.google.android.gmssystem.xml
etc/sysconfig/preinstalled_packages_com.google.android.gmssystem.xml
```

L'APK charge ses bibliothèques natives directement depuis l'archive (`extractNativeLibs=false`,
bibliothèques stockées sans compression). On peut donc l'installer comme les anciennes GApps le
faisaient : en appli système privilégiée.

`gapps-erofs-fix.zip` (dans les [Releases](https://github.com/jmsi34/lineage-24-gts210wifi/releases/latest)) fait cela depuis le recovery :

1. extrait `apex_payload.img` avec `fsck.erofs --extract` (outil inclus dans le recovery de cette
   ROM, voir `patches-t810/device_gts210wifi/0003-*`) ;
2. copie l'APK dans `/system/product/priv-app/PrebuiltGmsCore/` et les deux XML dans
   `/system/product/etc/permissions/` et `/system/product/etc/sysconfig/` ;
3. supprime l'APEX et son autorisation `allowed_apex_com.google.android.gmssystem.xml` ;
4. installe `/system/addon.d/99-gmscore-erofs-fix.sh`, qui conserve ces fichiers lors des
   mises à jour de LineageOS.

Le zip ne contient **aucun fichier Google** : uniquement des scripts. Sources dans
[`gapps-erofs-fix/`](../gapps-erofs-fix).

Une fois installé, le Play Store met GmsCore à jour normalement (dans `/data`).

## Ordre d'installation

ROM → MindTheGapps 17.0.0 **arm** → `gapps-erofs-fix.zip` → redémarrage. Détails : [INSTALL.md](INSTALL.md#4-installer-les-gapps-optionnel).

**Si la tablette a déjà démarré avec MindTheGapps sans le correctif**, le blocage persiste dans
`/data` : flasher `gapps-erofs-fix.zip`, puis **Factory reset → Format data**, puis redémarrer.

## Correctif à la main (sans le zip)

Depuis un PC Linux avec `erofs-utils` (`sudo apt install erofs-utils`) et adb, tablette dans
Lineage Recovery (*Apply update → Apply from ADB* donne un shell root) :

```bash
# Récupérer et extraire l'APEX
adb shell 'mkdir -p /mnt/sys && mount /dev/block/platform/15540000.dwmmc0/by-name/SYSTEM /mnt/sys'
adb pull /mnt/sys/system/product/apex/com.google.android.gmssystem.prodvic.apex gms.apex
unzip -p gms.apex apex_payload.img > payload.img
fsck.erofs --extract=gms payload.img

# Installer en priv-app
P=/mnt/sys/system/product
adb shell "rm $P/apex/com.google.android.gmssystem.prodvic.apex $P/etc/sysconfig/allowed_apex_com.google.android.gmssystem.xml; mkdir -p $P/priv-app/PrebuiltGmsCore"
adb push gms/priv-app/*/PrebuiltGmsCoreVic.apk $P/priv-app/PrebuiltGmsCore/PrebuiltGmsCore.apk
adb push gms/etc/permissions/*.xml $P/etc/permissions/privapp-permissions-gmscore.xml
adb push gms/etc/sysconfig/*.xml  $P/etc/sysconfig/preinstalled-packages-gmscore.xml
adb shell "chmod 755 $P/priv-app/PrebuiltGmsCore; chmod 644 $P/priv-app/PrebuiltGmsCore/* $P/etc/permissions/privapp-permissions-gmscore.xml $P/etc/sysconfig/preinstalled-packages-gmscore.xml; chcon -R u:object_r:system_file:s0 $P/priv-app/PrebuiltGmsCore $P/etc/permissions/privapp-permissions-gmscore.xml $P/etc/sysconfig/preinstalled-packages-gmscore.xml; sync; umount /mnt/sys"
```

Puis *Factory reset → Format data* et redémarrer.
