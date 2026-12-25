#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_ANDROID_CLEAN_SH_LOADED:-}" ]] && return
_ANDROID_CLEAN_SH_LOADED=1

ANDROID_CELAN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${ANDROID_CELAN_DIR}/../log.bash"
source "${ANDROID_CELAN_DIR}/../constan.bash"




disconnect_adb_all() {
  if command -v adb &> /dev/null || command -v adb.exe &> /dev/null; then
    log_info "Memutuskan semua sesi ADB host agar tidak menyisakan device offline..."
    adb disconnect &> /dev/null || true
  fi
}

# fungsi mematikan & menghapus service (murni compose)
stop_compose_target() {
  local compose_file="$1"
  local label="$2"
  local remove_volumes="${3:-false}"

  if [[ ! -f "$compose_file" ]]; then
    log_warn "File ${compose_file} (${label}) tidak ditemukan. Tidak ada service untuk dimatikan."
    return 0
  fi

  log_info "Mematikan semua container pada ${label}..."
  local down_args=("down" "--remove-orphans")
  if [[ "$remove_volumes" == "true" ]]; then
    down_args+=("-v")
  fi

  if docker compose -f "$compose_file" "${down_args[@]}"; then
    log_ok "Semua service ${label} berhasil dimatikan."
    return 0
  else
    log_error "Gagal mematikan service pada ${compose_file}."
    return 1
  fi
}



clean_compose_target() {
  local compose_file="$1"
  local label="$2"
  local target_dir
  target_dir=$(dirname "$compose_file")

  if [[ ! -d "$target_dir" ]]; then
    log_warn "Direktori ${target_dir} (${label}) tidak ditemukan."
    return 0
  fi

  read -rp "Yakin ingin mematikan & MENGHAPUS PERMANEN seluruh data ${label} di ${target_dir} (kecuali ${CLEAN_KEEP_FILES[*]})? (y/n): " confirm
  if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    log_info "Penghapusan ${label} dibatalkan."
    return 1
  fi

  #  Matikan container dan hapus named volumes
  stop_compose_target "$compose_file" "$label" "true"

  #  Bangun argumen pengecualian find dari array global CLEAN_KEEP_FILES
  local exclude_args=()
  for keep_item in "${CLEAN_KEEP_FILES[@]}"; do
    exclude_args+=("!" "-name" "$keep_item")
  done

  log_info "Membersihkan data & file compose di ${target_dir} (menyisakan: ${CLEAN_KEEP_FILES[*]})..."

  #  Hapus semua isi di dalam target_dir kecuali daftar di CLEAN_KEEP_FILES
  find "$target_dir" -mindepth 1 -maxdepth 1 "${exclude_args[@]}" -exec rm -rf {} + 2>/dev/null

  #  Fallback sudo jika masih ada sisa folder data milik root Android
  local remaining
  remaining=$(find "$target_dir" -mindepth 1 -maxdepth 1 "${exclude_args[@]}" 2>/dev/null)
  if [[ -n "$remaining" ]]; then
    if command -v sudo &> /dev/null; then
      log_warn "Sebagian folder data dimiliki oleh root Android. Meminta izin sudo untuk menghapus..."
      find "$target_dir" -mindepth 1 -maxdepth 1 "${exclude_args[@]}" -exec sudo rm -rf {} +
    else
      log_error "Gagal menghapus sisa file di ${target_dir}: Permission denied."
      return 1
    fi
  fi

  log_ok "Service dan data ${label} berhasil dibersihkan (folder & ${CLEAN_KEEP_FILES[*]} tetap dipertahankan)."
  return 0
}


# wrapper khusus masing-masing mode
stop_android_magisk() {
  local file_compose_magisk_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"
  stop_compose_target "$file_compose_magisk_target" "Android Setup Magisk"
}

stop_android_web() {
  local file_compose_web_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"
  stop_compose_target "$file_compose_web_target" "Android Web Scrcpy"
}

clean_android_magisk() {
  local file_compose_magisk_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"
  if clean_compose_target "$file_compose_magisk_target" "Android Setup Magisk"; then
    disconnect_adb_all
  fi
}

clean_android_web() {
  local file_compose_web_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"
  clean_compose_target "$file_compose_web_target" "Android Web Scrcpy"
}


