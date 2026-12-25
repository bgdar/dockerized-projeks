#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_ANDROID_RUN_SH_LOADED:-}" ]] && return
_ANDROID_RUN_SH_LOADED=1

ANDROID_RUN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"


source "${ANDROID_RUN_DIR}/../log.bash"
source "${ANDROID_RUN_DIR}/../constan.bash"
source "${ANDROID_RUN_DIR}/../prompts.bash"
source "${ANDROID_RUN_DIR}/../check.bash"
source "${ANDROID_RUN_DIR}/../helper.bash"
source "${ANDROID_RUN_DIR}/../download.bash"

source "${ANDROID_RUN_DIR}/../appendyml/android.bash"
source "${ANDROID_RUN_DIR}/../appendyml/core.bash"
source "${CORE_APPEND_DIR}/../templates/androids.bash"
source "${CORE_APPEND_DIR}/../templates/scrcpy.bash"

#
# Kategori Script untuk Android di kelompokan di sini aja 
#

create_android_setup_magisk() {
  check_all_prerequisites || return 1

  local file_compose_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"
  local file_compose_magisk_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"
  local file_compose_web_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"
  local target_image="redroid/redroid:12.0.0_mindthegapps_houdini_magisk"

  # Cek apakah image sudah ada & umurnya < 1 hari (86400 detik)
  local need_build=true
  if docker image inspect "$target_image" &> /dev/null; then
    local created_str created_epoch now_epoch age_seconds
    created_str=$(docker image inspect -f '{{.Created}}' "$target_image")
    created_epoch=$(date -d "$created_str" +%s 2>/dev/null || echo 0)
    now_epoch=$(date +%s)
    age_seconds=$(( now_epoch - created_epoch ))

    # 24 jamm : 86400
    if (( created_epoch > 0 && age_seconds < 86400 )); then
      log_ok "Image '${target_image}' baru di-build ($(( age_seconds / 3600 )) jam lalu). Melewati proses build."
      need_build=false
    else
      log_info "Image '${target_image}' sudah berumur lebih dari 1 hari."
      read -rp "Apakah ingin rebuild ulang image? (y/n) [default: n]: " ans_rebuild
      [[ ! "$ans_rebuild" =~ ^[Yy]$ ]] && need_build=false
    fi
  fi

  # Jalankan clone, setup venv/manual, & build image hanya jika need_build=true
  if [[ "$need_build" == "true" ]]; then
    if [[ ! -f "${ANDROID_MAGISK_FOLDER}redroid.py" ]]; then
      github_clone_repo "https://github.com/ayasa520/redroid-script.git" "$ANDROID_MAGISK_FOLDER" || return 1
      if [[ -d "${ANDROID_MAGISK_FOLDER}redroid-script" ]]; then
        cp -rf "${ANDROID_MAGISK_FOLDER}redroid-script/." "$ANDROID_MAGISK_FOLDER"
        rm -rf "${ANDROID_MAGISK_FOLDER}redroid-script"
      fi
    fi

    read -rp "Gunakan Python virtual environment (.venv) untuk build? (y/n) [default: y]: " use_venv
    use_venv="${use_venv:-y}"

    (
      cd "$ANDROID_MAGISK_FOLDER" || exit 1
      if [[ "$use_venv" =~ ^[Yy]$ ]]; then
        if [[ ! -d ".venv" ]]; then
          log_info "Membuat virtual environment baru (.venv)..."
          python3 -m venv .venv || exit 1
        else
          log_info "Virtual environment (.venv) sudah ada, langsung mengaktifkan..."
        fi
        source .venv/bin/activate 2>/dev/null || source .venv/Scripts/activate
      fi
      pip install -r requirements.txt && python3 redroid.py -a 12.0.0 -i -m -mtg
    ) || { log_error "Gagal build image redroid."; return 1; }
  fi

  # Setup node & jalankan docker compose
  local next_idx
  next_idx=$(get_next_index "$file_compose_target" "android")
  local default_port
  default_port=$(get_next_free_port 5555 "$file_compose_magisk_target" "$file_compose_web_target")

  read -rp "Prefix nama container [default: android -> android${next_idx}]: " input_prefix
  local prefix_name="${input_prefix:-android}"
  prefix_name="${prefix_name%%[0-9]*}"
  prefix_name="${prefix_name:-default}"

  read -rp "Berapa total node Android Magisk yang ingin dibuat? [default: 1]: " input_total
  local total_nodes="${input_total:-1}"

  read -rp "Mulai dari port host ADB berapa? [default: ${default_port}]: " input_port
  local start_port="${input_port:-$default_port}"


 # Hapus blok networks lama sementara jika menambahkan ke file compose eksisting
  [[ -f "$file_compose_target" ]] && sed -i '/^networks:/,$d' "$file_compose_target"

  # nOde ke  N service baru
  append_nodes_generic "template_android_setup_magisk" "$file_compose_target" "$prefix_name" "$start_port" "$total_nodes"
  # Generate ulang blok networks terisolasi di paling bawah file
  sync_isolated_networks "$file_compose_target"

  log_info "Menjalankan docker compose -f ${file_compose_target} up -d..."
  if docker compose -f "$file_compose_target" up -d; then
    log_ok "${total_nodes} container (${prefix_name}*) berhasil dijalankan."
    prompt_adb_and_scrcpy "$start_port" "$total_nodes" "android-magisk"  "$prefix_name"
  else
    log_error "Gagal menjalankan docker compose pada ${file_compose_target}."
  fi
}

# Menjalankan ulang container Android Setup Magisk yang sudah ada tanpa membuat node baru
start_android_setup_magisk() {
  check_docker || return 1

  local category="android-magisk"
  local file_compose_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"

  if [[ ! -f "$file_compose_target" ]]; then
    log_error "File ${file_compose_target} tidak ditemukan. Jalankan 'create-asm' terlebih dahulu."
    return 1
  fi

  log_info "Menjalankan ulang semua container pada ${file_compose_target}..."
  if docker compose -f "$file_compose_target" up -d; then
    log_ok "Semua service Android Setup Magisk berhasil dijalankan."

    # Hitung jumlah service & ambil port awal dari file compose
    local total_nodes start_port first_node prefix_name
    total_nodes=$(grep -cE "^  [a-zA-Z0-9_-]+:" "$file_compose_target")
    start_port=$(grep -oE "(127\.0\.0\.1:)?[0-9]+:5555" "$file_compose_target" | head -n 1 | sed -E 's/(127\.0\.0\.1:)?([0-9]+):5555/\2/')
    first_node=$(grep -E "^  [a-zA-Z0-9_-]+:" "$file_compose_target" | head -n 1 | tr -d ' :')
    prefix_name="${first_node%%[0-9]*}"

    prompt_adb_and_scrcpy "${start_port:-5555}" "${total_nodes:-1}" "$category" "${prefix_name:-android}"
  else
    log_error "Gagal menjalankan ulang service pada ${file_compose_target}."
    return 1
  fi
}


create_android_web_scrcpy() {
  check_all_prerequisites || return 1


  local file_compose_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"
  # *Bgdar : di panggil algi karean untuk get_next_index ( biat pure fn )
  local file_compose_magisk_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"
local file_compose_web_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"


  local next_idx
  next_idx=$(get_next_index "$file_compose_target" "android14-")
  local default_port
default_port=$(get_next_free_port 5555 "$file_compose_magisk_target" "$file_compose_web_target")

  read -rp "Prefix nama container [default: android14- -> menghasilkan android14-${next_idx}]: " input_prefix
  local prefix_name="${input_prefix:-android14-}"


if [[ "$prefix_name" != *- ]]; then
  prefix_name="${prefix_name%%[0-9]*}"
  prefix_name="${prefix_name:-android14-}"
fi

  read -rp "Berapa total node Android Web Scrcpy yang ingin dibuat? [default: 1]: " input_total
  local total_nodes="${input_total:-1}"

  read -rp "Mulai dari port host ADB berapa? [default: ${default_port}]: " input_port
  local start_port="${input_port:-$default_port}"

  read -rp "Port web untuk scrcpy-web? [default: 8000]: " input_web_port
  local web_port="${input_web_port:-8000}"

  # Pastikan scrcpy-web selalu berada di baris paling bawah file compose
  if [[ -f "$file_compose_target" ]] && grep -q "^  scrcpy-web:" "$file_compose_target"; then
    sed -i '/^  scrcpy-web:/,$d' "$file_compose_target"
  fi

  append_nodes_generic "template_android_web_scrcpy" "$file_compose_target" "$prefix_name" "$start_port" "$total_nodes"
  template_scrcpy_web_service "$web_port" >> "$file_compose_target"
  log_ok "Service 'scrcpy-web' (Port: ${web_port}) terpasang di ${file_compose_target}."

  log_step "Menjalankan Container Android Web Scrcpy"
  log_info "Menjalankan docker compose -f ${file_compose_target} up -d..."
  if docker compose -f "$file_compose_target" up -d; then
    log_ok "Container Android Web & scrcpy-web berhasil dijalankan."
    log_info "Menunggu 10 detik untuk menghubungkan scrcpy-web ke setiap node..."
    sleep 10

    # Hubungkan semua service Android yang terdaftar di file compose ke scrcpy-web
    local active_nodes
    active_nodes=$(grep -E "^  ${prefix_name}[0-9]+:" "$file_compose_target" | tr -d ' :')
    for node in $active_nodes; do
      docker exec scrcpy-web adb connect "${node}:5555" 2>/dev/null || true
    done

    log_ok "Akses tampilan web di: http://localhost:${web_port}"
  else
    log_error "Gagal menjalankan docker compose pada ${file_compose_target}."
  fi
}
# Menjalankan ulang container Android Web Scrcpy yang sudah ada tanpa membuat node baru
start_android_web_scrcpy() {
  check_docker || return 1

  local category="android-web"
  local file_compose_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"

  if [[ ! -f "$file_compose_target" ]]; then
    log_error "File ${file_compose_target} tidak ditemukan. Jalankan 'create-aws' terlebih dahulu."
    return 1
  fi

  log_info "Menjalankan ulang semua container pada ${file_compose_target}..."
  if docker compose -f "$file_compose_target" up -d; then
    log_ok "Semua service Android Web Scrcpy berhasil dijalankan."

    # Ambil port web scrcpy & informasikan alamat akses browser
    local web_port
    web_port=$(grep -oE "(127\.0\.0\.1:)?[0-9]+:8000" "$file_compose_target" | head -n 1 | sed -E 's/(127\.0\.0\.1:)?([0-9]+):8000/\2/')
    log_info "Akses scrcpy-web melalui browser di: http://localhost:${web_port:-8000}"
  else
    log_error "Gagal menjalankan ulang service pada ${file_compose_target}."
    return 1
  fi
}
