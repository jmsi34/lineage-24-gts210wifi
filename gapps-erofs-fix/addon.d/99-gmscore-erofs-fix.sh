#!/sbin/sh
#
# ADDOND_VERSION=2
#
# /system/addon.d/99-gmscore-erofs-fix.sh
# Installé par gapps-erofs-fix.zip. Lors d'une mise à jour de LineageOS, sauvegarde puis
# restaure GmsCore installé en priv-app (sorti de l'APEX EROFS de MindTheGapps), et supprime
# l'APEX EROFS si le script addon.d de MindTheGapps l'a remis (s'exécute après lui : 30 < 99).

. /tmp/backuptool.functions

list_files() {
cat <<EOF
product/priv-app/PrebuiltGmsCore/PrebuiltGmsCore.apk
product/etc/permissions/privapp-permissions-gmscore.xml
product/etc/sysconfig/preinstalled-packages-gmscore.xml
EOF
}

case "$1" in
  backup)
    list_files | while read FILE DUMMY; do
      backup_file $S/"$FILE"
    done
  ;;
  restore)
    list_files | while read FILE REPLACEMENT; do
      R=""
      [ -n "$REPLACEMENT" ] && R="$S/$REPLACEMENT"
      [ -f "$C/$S/$FILE" ] && restore_file $S/"$FILE" "$R"
    done
  ;;
  pre-backup)
    # Stub
  ;;
  post-backup)
    # Stub
  ;;
  pre-restore)
    # Stub
  ;;
  post-restore)
    if [ -f $S/product/priv-app/PrebuiltGmsCore/PrebuiltGmsCore.apk ]; then
      rm -f $S/product/apex/com.google.android.gmssystem*.apex \
            $S/product/etc/sysconfig/allowed_apex_com.google.android.gmssystem.xml
      rmdir $S/product/apex 2>/dev/null
    fi
  ;;
esac
