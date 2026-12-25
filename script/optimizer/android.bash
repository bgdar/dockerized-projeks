#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_ANDROID_OPTIMIZE_SH_LOADED:-}" ]] && return
_ANDROID_OPTIMIZE_SH_LOADED=1

ANDROID_OPTIMIZE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${ANDROID_OPTIMIZE_DIR}/../log.bash"

# FUNGSI OPTIMASI RINGAN ANDROID (DISABLE ANIMASI)
optimize_android_performance() {
  local target="$1" # Contoh: "localhost:5555"

  log_info "Menerapkan mode ringan (mematikan animasi) pada ${target}..."
  adb -s "$target" shell settings put global window_animation_scale 0
  adb -s "$target" shell settings put global transition_animation_scale 0
  adb -s "$target" shell settings put global animator_duration_scale 0
  log_ok "Animasi berhasil dinonaktifkan pada ${target}."
}
