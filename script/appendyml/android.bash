#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_ANDROID_APPEND_SH_LOADED:-}" ]] && return
_ANDROID_APPEND_SH_LOADED=1

ANDROID_APPEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${ANDROID_APPEND_DIR}/../constan.bash"

append_android_setup_magisk() {
  local total_nodes="${1:-1}"
  local start_port="${2:-5555}"

  local file_compose_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"


  append_nodes_generic "template_android_setup_magisk" "$file_compose_target" "android" "$start_port" "$total_nodes"
}


