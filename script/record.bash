#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_RECORD_SH_LOADED:-}" ]] && return
_RECORD_SH_LOADED=1

LOG_SERVICE_FILE="log_setup_service"

RECORD_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${CHECK_DIR}/log.bash"

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_RECORD_SH_LOADED:-}" ]] && return
_RECORD_SH_LOADED=1




# Format baris: <timestamp>|<nama_container>|<host_port>|<status>
record_service_log() {
  local category="$1"       # Contoh: "android" atau "android-web"
  local container_name="$2" # Contoh: "android1"
  local host_port="$3"      # Contoh: "5555"
  local status="${4:-RUNNING}"
  local log_file="${LOG_SERVICE_FILE}_${category}.txt"
  local timestamp
  timestamp=$(date '+%Y-%m-%d %H:%M:%S')

  # Hapus entri lama untuk container yang sama agar tidak duplikat, lalu append yang terbaru
  if [[ -f "$log_file" ]]; then
    grep -v "|${container_name}|" "$log_file" > "${log_file}.tmp" 2>/dev/null || true
    mv "${log_file}.tmp" "$log_file"
  fi

  echo "${timestamp}|${container_name}|${host_port}|${status}" >> "$log_file"
  log_info "Tercatat di ${log_file}: ${container_name} (Port: ${host_port} -> ${status})"
}

# Bersihkan log saat service di-stop atau di-clean
clear_service_log() {
  local category="$1"
  local log_file="log_setup_service_${category}.txt"
  if [[ -f "$log_file" ]]; then
    rm -f "$log_file"
    log_info "File log ${log_file} dibersihkan."
  fi
}


