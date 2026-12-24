#/bin/bash

ANDROID_MAGISK_FOLDER="./androids-setup-magisk/"
ANDROID_WEB_FILE="./androids-web-scrcpy/"

COMPOSE_FILE="docker-compose.yml"



# Definisi Warna ANSI
CYAN='\033[1;36m'
BLUE='\033[1;34m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
RED='\033[1;31m'
GRAY='\033[0;90m'
BOLD='\033[1m'
NC='\033[0m' # Reset Color


# FUNGSI GENERATE INFO TEXT / LOGGER
log_msg() {
   
# Ubah ke huruf besar (INFO, OK, WARN, ERROR, STEP)
  local level="${1^^}" 
  local message="$2"

  case "$level" in
    "INFO")
      echo -e "${BLUE}[INFO]${NC} ${message}"
      ;;
    "OK"|"SUCCESS")
      echo -e "${GREEN}[OK]${NC}   ${message}"
      ;;
    "WARN"|"WARNING")
      echo -e "${YELLOW}[WARN]${NC} ${message}"
      ;;
    "ERROR"|"ERR")
      echo -e "${RED}[ERR]${NC}  ${message}" >&2
      ;;
    "STEP")
      echo -e "\n${CYAN}==> ${BOLD}${message}${NC}"
      ;;
    *)
      echo -e "${GRAY}[LOG]${NC}  ${message}"
      ;;
  esac
}
# Shortcut helper agar pemanggilan di skrip lebih singkat & bersih
log_info()  { log_msg "INFO" "$1"; }
log_ok()    { log_msg "OK" "$1"; }
log_warn()  { log_msg "WARN" "$1"; }
log_error() { log_msg "ERROR" "$1"; }
log_step()  { log_msg "STEP" "$1"; }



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


# ----------------  FUNGSI DOWNLOAD -------------------
github_clone_repo() {
  local repo_input="$1"       # Bisa format "owner/repo" atau full URL "https://github.com..."
  local target_base_dir="${2:-./repos}"
  local branch_name="$3"      # Opsional: nama branch spesifik

  check_git || return 1

  # Normalisasi input menjadi URL GitHub HTTPS yang valid
  local repo_url
  if [[ "$repo_input" =~ ^https?:// ]] || [[ "$repo_input" =~ ^git@ ]]; then
    repo_url="$repo_input"
  else
    repo_url="https://github.com/{repo_input}.git"
  fi

  # Ekstrak nama folder repo otomatis dari URL (hapus akhiran .git)
  local repo_name
  repo_name=$(basename "${repo_url%.git}")
  local dest_dir="${target_base_dir}/${repo_name}"

  mkdir -p "$target_base_dir"

  # Jika folder repo sudah ada sebelumnya, tawarkan git pull atau re-clone
  if [[ -d "${dest_dir}/.git" ]]; then
    log_warn "Repositori '${repo_name}' sudah ada di ${dest_dir}."
    read -rp "Apakah ingin memperbarui dengan 'git pull'? (y/n): " ans_pull
    if [[ "$ans_pull" =~ ^[Yy]$ ]]; then
      log_info "Memperbarui '${repo_name}'..."
      if git -C "$dest_dir" pull --ff-only; then
        log_ok "Repositori '${repo_name}' berhasil diperbarui di: ${dest_dir}"
        return 0
      else
        log_error "Gagal melakukan git pull pada ${dest_dir}."
        return 1
      fi
    else
      log_info "Melewati pembaruan untuk '${repo_name}'."
      return 0
    fi
  fi

  # Susun argumen git clone (shallow clone --depth 1 agar cepat & hemat kuota)
  local clone_args=("clone" "--depth" "1")
  if [[ -n "$branch_name" ]]; then
    clone_args+=("--branch" "$branch_name")
  fi
  clone_args+=("$repo_url" "$dest_dir")

  log_info "Mengkloning '${repo_url}' ke ${dest_dir}..."
  if git "${clone_args[@]}"; then
    log_ok "Berhasil di-clone ke: ${dest_dir}"
    return 0
  else
    log_error "Gagal mengkloning repositori: ${repo_url}"
    rm -rf "$dest_dir"
    return 1
  fi
}

# FUNGSI TEMPLATE & GENERATOR COMPOSE


template_android_setup_magisk() {
  local node_name="${1:-android1}"
  local host_port="${2:-5555}"
  local serial_no="${3:-R58M91A2B3C}"

  cat <<EOF
  ${node_name}:
    image: redroid/redroid:12.0.0_mindthegapps_houdini_magisk
    container_name: ${node_name}
    privileged: true
    volumes:
      - ./${node_name}-data:/data
    ports:
      - "${host_port}:5555"
    deploy:
      resources:
        limits:
          cpus: "1.5"
          memory: 2G
    command:
      - androidboot.redroid_width=540
      - androidboot.redroid_height=960
      - androidboot.redroid_fps=15
      - androidboot.redroid_dpi=160
      - androidboot.redroid_gpu_mode=host
      - androidboot.use_memfd=true
      - ro.setupwizard.mode=DISABLED
      - ro.product.cpu.abilist=x86_64,arm64-v8a,x86,armeabi-v7a,armeabi
      - ro.product.cpu.abilist64=x86_64,arm64-v8a
      - ro.product.cpu.abilist32=x86,armeabi-v7a,armeabi
      - ro.dalvik.vm.isa.arm=x86
      - ro.dalvik.vm.isa.arm64=x86_64
      - ro.enable.native.bridge.exec=1
      - ro.dalvik.vm.native.bridge=libhoudini.so
      - ro.product.brand=google
      - ro.product.model=Pixel 6
      - ro.serialno=${serial_no}
      - ro.boot.serialno=${serial_no}
      - persist.sys.timezone=Asia/Jakarta
EOF
}
template_android_web_scrcpy() {
  local node_name="${1:-android14-1}"
  local host_port="${2:-5555}"
  local serial_no="${3:-R58M91A2B3C}"

  cat <<EOF
  ${node_name}:
    image: redroid/redroid:14.0.0-latest
    container_name: ${node_name}
    privileged: true
    volumes:
      - ./data-${node_name}:/data
    ports:
      - "${host_port}:5555"
    command:
      - androidboot.redroid_width=720
      - androidboot.redroid_height=1280
      - androidboot.redroid_fps=30
      - androidboot.redroid_dpi=320
      - androidboot.use_memfd=true
      - androidboot.redroid_gpu_mode=guest
      - androidboot.redroid_net_ndns=1
      - androidboot.redroid_net_dns1=8.8.8.8
      - ro.serialno=${serial_no}
      - ro.boot.serialno=${serial_no}
      - ro.secure=0
EOF
}

template_scrcpy_web_service() {
  local web_port="${1:-8000}"
  cat <<EOF
  scrcpy-web:
    image: shmayro/scrcpy-web:latest
    container_name: scrcpy-web
    ports:
      - "${web_port}:8000"
EOF
}

# ----------- HELPER untuk HITUNG INDEX & PORT BERIKUTNYA OTOMATIS ----------- 
get_next_index() {
  local compose_file="$1"
  local prefix="$2"
  local idx=1

  if [[ -f "$compose_file" ]]; then
    while grep -q "^  ${prefix}${idx}:" "$compose_file" 2>/dev/null; do
      ((idx++))
    done
  fi
  echo "$idx"
}

# Penggunaan: get_next_free_port <base_port> <file_compose_1> [file_compose_2 ...]

get_next_free_port() {
  local port="${1:-5555}"
  shift
  local target_files=("$@")

  while true; do
    if [[ ${#target_files[@]} -gt 0 ]] && grep -qs "\"${port}:5555\"" "${target_files[@]}" 2>/dev/null; then
      ((port++))
      continue
    fi
    if docker ps --format '{{.Ports}}' 2>/dev/null | grep -q ":${port}->"; then
      ((port++))
      continue
    fi
    break
  done

  echo "$port"
}

# --------- FUNGSI MEMASUKAN TEMPLATE ------------------ 

# Fungsi generik untuk menambahkan N node ke file compose manapun

append_nodes_generic() {
  local template_fn="$1"
  local compose_file="$2"
  local prefix_name="$3"
  local start_port="$4"
  local total_nodes="$5"

  mkdir -p "$(dirname "$compose_file")"

  if [[ ! -f "$compose_file" ]] || ! grep -q "^services:" "$compose_file"; then
    echo "services:" > "$compose_file"
  fi

  local added=0
  local idx=1
  local candidate_port="$start_port"

  while (( added < total_nodes )); do
    local node_name="${prefix_name}${idx}"

  #  Cek di file compose maupun di seluruh container Docker (running & stopped)
    if grep -q "^  ${node_name}:" "$compose_file" || \
       docker ps -a --format '{{.Names}}' 2>/dev/null | grep -qx "$node_name"; then
      log_warn "Container '${node_name}' sudah ada di file compose atau Docker daemon, dilewati."
      ((idx++))
      continue
    fi

    #Cari port kosong yang belum dipakai di file compose ini
    while grep -q "\"${candidate_port}:5555\"" "$compose_file"; do
      ((candidate_port++))
    done

    local random_serial
    random_serial=$(tr -dc 'A-Z0-9' < /dev/urandom | head -c 11)

    "$template_fn" "$node_name" "$candidate_port" "$random_serial" >> "$compose_file"
    log_ok "Menambahkan '${node_name}' (Port: ${candidate_port}, Serial: ${random_serial}) ke ${compose_file}."

    ((added++))
    ((idx++))
    ((candidate_port++))
  done
}


append_android_setup_magisk() {
  local total_nodes="${1:-1}"
  local start_port="${2:-5555}"

  local file_compose_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"


  append_nodes_generic "template_android_setup_magisk" "$file_compose_target" "android" "$start_port" "$total_nodes"
}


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


# ----------- FUNGSI INTERAKTIF ADB & SCRCPY ---------- 


prompt_adb_and_scrcpy() {
  local start_port="${1:-5555}"
  local total_nodes="${2:-1}"

  echo ""
  read -rp "Apakah ingin menjalankan ADB connect ke semua node (${total_nodes} node)? (y/n): " ans_adb
  if [[ "$ans_adb" =~ ^[Yy]$ ]]; then
    if check_adb; then
      log_info "Menunggu daemon adbd Android siap (maksimal 60 detik per node)..."
      for (( i=0; i<total_nodes; i++ )); do
        local target="localhost:$(( start_port + i ))"
        local attempt=1
        local max_attempts=12
        local connected=false

        # Bersihkan status offline lama satu kali sebelum polling
        adb disconnect "$target" &> /dev/null

        while (( attempt <= max_attempts )); do
          adb connect "$target" &> /dev/null
          if adb devices | grep -qE "^${target}[[:space:]]+device$"; then
            log_ok "${target} sudah ONLINE (device)."
            connected=true
            break
          fi
          log_info "Menunggu ${target} booting... (${attempt}/${max_attempts})"
          sleep 5
          ((attempt++))
        done

        if [[ "$connected" == "false" ]]; then
          log_warn "${target} belum online setelah 60 detik. Cek 'docker logs' jika container berhenti."
        fi
      done

      adb devices

      echo ""
      read -rp "Apakah ingin membuka layar dengan scrcpy untuk semua node? (y/n): " ans_scrcpy
      if [[ "$ans_scrcpy" =~ ^[Yy]$ ]]; then
        if check_scrcpy; then
          for (( i=0; i<total_nodes; i++ )); do
            local target="localhost:$(( start_port + i ))"
            log_info "Menjalankan scrcpy untuk ${target} (mode ringan)..."
            scrcpy -s "$target" --no-audio --max-fps=15 --video-bit-rate=1M &
          done
        fi
      fi
    fi
  fi
}

# ----------FUNGSI EKSEKUSI UTAMA 

# ==========================================


run_android_setup_magisk() {
  check_all_prerequisites || return 1

  local file_compose_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"

  # *Bgdar : di panggil algi karean untuk get_next_index ( biat pure fn )
local file_compose_magisk_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"
local file_compose_web_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"

  #  Cek git, clone repo ke ANDROID_MAGISK_FOLDER, dan pindahkan isinya ke root folder tersebut
  if [[ ! -f "${ANDROID_MAGISK_FOLDER}redroid.py" ]]; then
    github_clone_repo "https://github.com/ayasa520/redroid-script.git" "$ANDROID_MAGISK_FOLDER" || return 1
    if [[ -d "${ANDROID_MAGISK_FOLDER}redroid-script" ]]; then
      cp -rf "${ANDROID_MAGISK_FOLDER}redroid-script/." "$ANDROID_MAGISK_FOLDER"
      rm -rf "${ANDROID_MAGISK_FOLDER}redroid-script"
    fi
  fi

  #  Opsi Virtual Environment / Manual, install requirements.txt, & build image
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


  #  Setup node & jalankan docker compose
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

  append_nodes_generic "template_android_setup_magisk" "$file_compose_target" "$prefix_name" "$start_port" "$total_nodes"

  log_info "Menjalankan docker compose -f ${file_compose_target} up -d..."
  if docker compose -f "$file_compose_target" up -d; then
    log_ok "${total_nodes} container (${prefix_name}*) berhasil dijalankan."
    prompt_adb_and_scrcpy "$start_port" "$total_nodes"
  else
    log_error "Gagal menjalankan docker compose pada ${file_compose_target}."
  fi
}
run_android_web_scrcpy() {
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


# ------------ FUNGSI MEMATIKAN & MENGHAPUS SERVICE -------- 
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

  read -rp "Yakin ingin mematikan & MENGHAPUS PERMANEN seluruh data ${label} di ${target_dir}? (y/n): " confirm
  if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    log_info "Penghapusan ${label} dibatalkan."
    return 1
  fi

  # Panggil fungsi stop_compose_target dengan flag hapus volume (true)
  stop_compose_target "$compose_file" "$label" "true"

  log_info "Menghapus folder data & file compose di ${target_dir}..."
  rm -rf "$target_dir" 2>/dev/null

  # Jika folder masih ada karena file dibuat oleh root container Android, gunakan sudo
  if [[ -d "$target_dir" ]]; then
    if command -v sudo &> /dev/null; then
      log_warn "Sebagian folder data dimiliki oleh root Android. Meminta izin sudo untuk menghapus..."
      sudo rm -rf "$target_dir"
    else
      log_error "Gagal menghapus ${target_dir}: Permission denied (jalankan skrip dengan hak akses administrator/root)."
      return 1
    fi
  fi

  log_ok "Seluruh service dan data ${label} berhasil dihapus bersih."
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


# ==========================================
#  MAIN LOOP / ARGUMENT HANDLER
# ==========================================
show_help() {
  # Definisi Warna ANSI
  # local CYAN='\033[1;36m'
 

  echo -e "${CYAN}"
  cat << "EOF"
                    ##         .
              ## ## ##        ==
           ## ## ## ## ##    ===
       /"""""""""""""""""\___/ ===
  ~~~ {~~ ~~~~ ~~~ ~~~~ ~~~ ~ /  ===- ~~~
       \______ o           __/
         \    \         __/
          \____\_______/
EOF
  echo -e "${BLUE}"
  cat << "EOF"
   ____   ___   ____ _  _______ ____  ___ __________ ____  

  |  _ \ / _ \ / ___| |/ / ____|  _ \|_ _|__  / ____|  _ \ 
  | | | | | | | |   | ' /|  _| | |_) || |  / /|  _| | | | |
  | |_| | |_| | |___| . \| |___|  _ < | | / /_| |___| |_| |
  |____/ \___/ \____|_|\_\_____|_| \_\___/____|_____|____/ 
EOF
  echo -e "${GRAY}  :: Docker Projek by @Bgdar ::${NC}"
  echo ""
  echo -e "${BOLD}Penggunaan:${NC}"
  echo -e "  Ketik perintah di prompt atau jalankan via argumen (${GRAY}./setup.sh <cmd>${NC}):"
  echo ""
  echo -e "${GRAY}  +-----------------------------+---------------------------------------------------------------+${NC}"
  echo -e "  | ${GREEN}asm${NC} | ${GREEN}android-setup-magisk${NC}  | Setup N node Android 12 (Magisk + Houdini + GApps) & scrcpy   |"
  echo -e "  | ${CYAN}aws${NC} | ${CYAN}android-web-scrcpy${NC}    | Setup N node Android 14 + scrcpy-web (akses via browser)      |"
 echo -e "  | ${YELLOW}stop-asm${NC}                    | Matikan semua service container Android Setup Magisk          |"
  echo -e "  | ${YELLOW}stop-aws${NC}                    | Matikan semua service container Android Web Scrcpy            |"
  echo -e "  | ${RED}clean-asm${NC}                   | Matikan & hapus permanen container + data Android Magisk      |"
  echo -e "  | ${RED}clean-aws${NC}                   | Matikan & hapus permanen container + data Android Web Scrcpy  |"
  echo -e "  | ${YELLOW}-h${NC}  | ${YELLOW}--help${NC}                | Tampilkan panel bantuan ini                                   |"
  echo -e "  | ${RED}exit${NC}| ${RED}quit${NC}                  | Keluar dari skrip                                             |"
  echo -e "${GRAY}  +-----------------------------+---------------------------------------------------------------+${NC}"
  echo ""
}


# ------- ARGUMENT INPUT 
# Mendukung eksekusi langsung via argumen CLI (misal: ./setup.sh asm)
if [[ -n "$1" ]]; then
  case "$1" in
    "-h"|"--help") show_help; exit 0 ;;
    "asm"|"android-setup-magisk") run_android_setup_magisk; exit 0 ;;
    "aws"|"android-web-scrcpy") run_android_web_scrcpy; exit 0 ;;

    "stop-asm")  stop_android_magisk; exit 0 ;;
    "stop-aws")  stop_android_web;exit 0  ;;
    "clean-asm") clean_android_magisk;exit 0 ;;
    "clean-aws") clean_android_web;exit 0 ;;


    *) log_warn "Perintah tidak dikenal: $1"; show_help; exit 1 ;;
  esac
fi


# -------- READ EVENT LOOP --------- 
# Mendukung input interaktif (while read)
show_help
while printf "> " && IFS= read -r line || [[ -n "$line" ]]; do
  case "$line" in
    "-h" | "h" |"--help" | "help")show_help;;
    
    "asm"|"android-setup-magisk") run_android_setup_magisk;;
    "aws"|"android-web-scrcpy") run_android_web_scrcpy ;;
    
    "stop-asm")  stop_android_magisk ;;
    "stop-aws")  stop_android_web ;;
    "clean-asm") clean_android_magisk ;;
    "clean-aws") clean_android_web ;;

    "exit"|"quit")
 file_compose_magisk_target="${ANDROID_MAGISK_FOLDER}${COMPOSE_FILE}"
      file_compose_web_target="${ANDROID_WEB_FOLDER}${COMPOSE_FILE}"

      if docker ps --format '{{.Names}}' 2>/dev/null | grep -qE "^(android|scrcpy-web)"; then
        log_warn "Terdeteksi container Android / scrcpy-web masih aktif berjalan di background."
        echo "  1) Matikan container saja (stop)"
        echo "  2) Matikan & hapus permanen container + data (clean)"
        echo "  3) Biarkan tetap berjalan di background"
        read -rp "Pilihan [1/2/3, default: 3]: " ans_exit

        case "$ans_exit" in
          "1")
            [[ -f "$file_compose_magisk_target" ]] && stop_android_magisk
            [[ -f "$file_compose_web_target" ]] && stop_android_web
            ;;
          "2")
            [[ -f "$file_compose_magisk_target" ]] && clean_android_magisk
            [[ -f "$file_compose_web_target" ]] && clean_android_web
            ;;
          *)
            log_info "Container dibiarkan tetap berjalan. Jalankan '${BOLD}./setup.bash stop-asm${NC}' atau '${BOLD}./setup.bash stop-aws${NC}' nanti untuk menutupnya."
            ;;
        esac
      fi
      log_ok "Sampai jumpa!"
      break
      ;;
    "")
      ;;
    *)
      log_warn "perintah tidak di kenal"
      ;;
  esac
done

