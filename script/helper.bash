#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_HELPER_SH_LOADED:-}" ]] && return
_HELPER_SH_LOADED=1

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

# Byte pertama MAC address Docker/Linux harus berupa bilangan genap dengan bit ke-2 aktif (seperti 02, 06, 0a, 0e) agar dikenali kernel sebagai Locally Administered Unicast MAC dan tidak ditolak Dock
generate_random_mac() {
  printf '02:%02x:%02x:%02x:%02x:%02x\n' \
    $((RANDOM % 256)) \
    $((RANDOM % 256)) \
    $((RANDOM % 256)) \
    $((RANDOM % 256)) \
    $((RANDOM % 256))
}
