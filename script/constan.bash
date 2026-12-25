
#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_CONSTAN_SH_LOADED:-}" ]] && return
_CONSTAN_SH_LOADED=1

ANDROID_MAGISK_FOLDER="./androids-setup-magisk/"
ANDROID_WEB_FOLDER="./androids-web-scrcpy/"

COMPOSE_FILE="docker-compose.yml"



# Element / file yang di pertahanakan untuk tidak di hapus 
CLEAN_KEEP_FILES=(
  "README.md"
  ".gitignore"
)






