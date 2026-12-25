#!/usr/bin/env bash

CHECK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${CHECK_DIR}/log.bash"

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_CHECK_SH_LOADED:-}" ]] && return
_CHECK_SH_LOADED=1


# ------ DETEKSI OS & KOMPATIBILITAS WINDOWS --------- 
detect_os() {
  case "$(uname -s)" in
    Linux*)
      if grep -qiE "microsoft|wsl" /proc/version 2>/dev/null; then
        echo "WSL"
      else
        echo "LINUX"
      fi
      ;;
    CYGWIN*|MINGW*|MSYS*)
      echo "WINDOWS_BASH"
      ;;
    Darwin*)
      echo "MACOS"
      ;;
    *)
      echo "UNKNOWN"
      ;;
  esac
}

check_os_compatibility() {
  local os_type
  os_type=$(detect_os)

  case "$os_type" in
    "LINUX")
      # Cek modul binder untuk Redroid di Linux native
      if ! grep -q "binder" /proc/filesystems 2>/dev/null; then
        log_warn "Modul kernel 'binder' belum aktif. Mencoba memuat modprobe binder_linux..."
        sudo modprobe binder_linux devices="binder,hwbinder,vndbinder" 2>/dev/null || \
          log_warn "Gagal memuat binder_linux otomatis. Pastikan kernel mendukung binder untuk Redroid."
      fi
      ;;
    "WSL")
      log_info "Terdeteksi berjalan di Windows (WSL2)."
      # Matikan konversi path otomatis jika memanggil .exe Windows
      export MSYS_NO_PATHCONV=1
      if ! grep -q "binder" /proc/filesystems 2>/dev/null; then
        log_warn "WSL2 terdeteksi tanpa modul 'binder'. Redroid butuh custom WSL2 kernel dengan CONFIG_ANDROID_BINDER_IPC=y."
      fi
      ;;
    "WINDOWS_BASH")
      log_warn "Terdeteksi berjalan di Git Bash / MSYS Windows."
      export MSYS_NO_PATHCONV=1
      # Helper agar bisa memanggil adb.exe / scrcpy.exe jika ada di PATH Windows
      log_info "Pastikan menggunakan WSL2 backend di Docker Desktop dan ekstensi .exe tersedia di PATH."
      ;;
    "MACOS")
      log_error "Redroid membutuhkan kernel Linux (binder) dan tidak dapat berjalan native di macOS."
      return 1
      ;;
  esac
  return 0
}


# -------- FUNGSI PENGECEKAN DEPENDENSI SISTEM-------

check_git() {
  if ! command -v git &> /dev/null && ! command -v git.exe &> /dev/null; then
    log_error "'git' tidak ditemukan di sistem. Silakan instal Git terlebih dahulu."
    return 1
  fi
  return 0
}
check_docker() {
  if ! command -v docker &> /dev/null; then
    log_error "'docker' tidak ditemukan di sistem. Silakan instal Docker Engine / Docker Desktop."
    return 1
  fi

  if ! docker info &> /dev/null; then
    log_error "Docker terinstal, tetapi Docker Daemon belum berjalan. Silakan nyalakan Docker terlebih dahulu."
    return 1
  fi

  if ! docker compose version &> /dev/null; then
    log_error "Plugin 'docker compose' (v2) tidak ditemukan. Pastikan Docker Compose v2 terinstal."
    return 1
  fi

  return 0
}
check_adb() {
  if ! command -v adb &> /dev/null; then
    log_error  "adb tidak ditemukan di sistem. Silakan instal android-tools terlebih dahulu."
    return 1
  fi
  return 0
}

check_scrcpy() {
  if ! command -v scrcpy &> /dev/null; then
    log_error  "'scrcpy' tidak ditemukan di sistem. Silakan instal scrcpy terlebih dahulu."
    return 1
  fi
  return 0
}
# Pengecekan menyeluruh sebelum menjalankan setup
check_all_prerequisites() {
  log_step "Memeriksa Kompatibilitas Sistem & Dependensi"
  check_os_compatibility || return 1
  check_docker || return 1
  log_ok "Docker & lingkungan sistem siap digunakan."
  return 0
}


