#!/sbin/sh
#
# ADDOND_VERSION=2
#
# Preserve pixel4a_volte init rc across LineageOS OTA updates.
#

. /tmp/backuptool.functions

list_files() {
cat <<EOF
etc/init/pixel4a_volte.rc
addon.d/90-pixel4a-volte.sh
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
  pre-backup|post-backup|pre-restore|post-restore)
  ;;
esac
