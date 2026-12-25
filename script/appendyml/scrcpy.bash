#!/usr/bin/env bash


# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_SCRCPY_SH_LOADED:-}" ]] && return
_SCRCPY_SH_LOADED=1


SCRCPY_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${SCRCPY_DIR}/../log.bash"
source "${SCRCPY_DIR}/../constan.bash"



append_android_web_scrcpy() {
  local total_nodes="${1:-1}"
  local start_port="${2:-5555}"
  local web_port="${3:-8000}"
  local file_compose_web_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"

  # Jika scrcpy-web sudah ada di bawah file, hapus sementara agar node baru tetap di atasnya
  if [[ -f "$file_compose_web_target" ]] && grep -q "^  scrcpy-web:" "$file_compose_web_target"; then
    sed -i '/^  scrcpy-web:/,$d' "$file_compose_web_target"
  fi

  append_nodes_generic "template_android_web_scrcpy" "$file_compose_web_target" "android14-" "$start_port" "$total_nodes"

  # Tambahkan kembali service scrcpy-web di bagian paling bawah
  template_scrcpy_web_service "$web_port" >> "$file_compose_web_target"
  log_ok "Service 'scrcpy-web' (Port: ${web_port}) terpasang di ${file_compose_web_target}."
}
