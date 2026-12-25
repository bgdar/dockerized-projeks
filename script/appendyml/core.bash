#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_APPEND_CORE_SH_LOADED:-}" ]] && return
_APPEND_CORE_SH_LOADED=1



CORE_APPEND_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${CORE_APPEND_DIR}/../log.bash"
source "${CORE_APPEND_DIR}/../helper.bash"
source "${CORE_APPEND_DIR}/../templates/network.bash"


# Fungsi generik untuk menambahkan N node ke file compose manapun

append_nodes_generic() {
  local template_fn="$1"
  local compose_file="$2"
  local prefix_name="$3"
  local start_port="$4"
  local total_nodes="$5"

  mkdir -p "$(dirname "$compose_file")"

  if [[ ! -f "$compose_file" ]] || ! grep -q "^services:" "$compose_file"; then
    #*Bgdar :bukan step njay , ini menulis ke compose_file  
    # log_step "services:" > "$compose_file"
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

  # Cari port kosong (mendukung format "5555:5555" maupun "127.0.0.1:5555:5555")
    while grep -q ":${candidate_port}:5555\"" "$compose_file" || \
          grep -q "\"${candidate_port}:5555\"" "$compose_file"; do
      ((candidate_port++))
    done

    local random_serial
  random_serial=$(tr -dc 'A-Z0-9' < /dev/urandom | head -c 11)
    random_mac=$(generate_random_mac)

    "$template_fn" "$node_name" "$candidate_port" "$random_serial" "$random_mac" >> "$compose_file"
    log_ok "Menambahkan '${node_name}' (Port: ${candidate_port}, Serial: ${random_serial}) ke ${compose_file}."

    ((added++))
    ((idx++))
    ((candidate_port++))
  done
}


# Pure helper untuk menyinkronkan blok 'networks:' paling bawah sesuai service yang ada
sync_isolated_networks() {
  local compose_file="$1"

  [[ ! -f "$compose_file" ]] && return 1

  # Hapus blok 'networks:' lama jika sudah ada agar tidak duplikat
  if grep -q "^networks:" "$compose_file"; then
    sed -i '/^networks:/,$d' "$compose_file"
  fi

  # Ambil semua nama service Android (kecuali scrcpy-web)
  local all_services
  all_services=$(grep -E "^  [a-zA-Z0-9_-]+:" "$compose_file" | grep -v "^  scrcpy-web:" | tr -d ' :')

  if [[ -n "$all_services" ]]; then
    echo "" >> "$compose_file"
    echo "networks:" >> "$compose_file"
    for svc in $all_services; do
      template_isolated_network "$svc" >> "$compose_file"
    done
  fi
}


