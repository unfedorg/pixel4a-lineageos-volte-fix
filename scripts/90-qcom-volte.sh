#!/sbin/sh
#
# ADDOND_VERSION=2
#
# Preserve qcom_volte init rc across LineageOS OTA updates.
#

. /tmp/backuptool.functions

list_files() {
cat <<EOF
etc/init/qcom_volte.rc
addon.d/90-qcom-volte.sh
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
