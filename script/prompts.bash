#!/usr/bin/env bash

PROMPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${PROMPT_DIR}/log.bash"
source "${CHECK_DIR}/record.bash"
source "${CHECK_DIR}/optimizer/android.bash"

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_PROMPT_SH_LOADED:-}" ]] && return
_PROMPT_SH_LOADED=1




prompt_adb_and_scrcpy() {
  local start_port="${1:-5555}"
  local total_nodes="${2:-1}"
  local category="${3:-android}"
  local prefix_name="${4:-android}"

  echo ""
  read -rp "Apakah ingin menjalankan ADB connect ke semua node (${total_nodes} node)? (y/n): " ans_adb
  if [[ "$ans_adb" =~ ^[Yy]$ ]]; then
    if check_adb; then
      log_info "Menunggu daemon adbd Android siap (maksimal 60 detik total untuk ${total_nodes} node)..."

      # Bersihkan status offline lama satu kali sebelum polling
      for (( i=0; i<total_nodes; i++ )); do
        adb disconnect "localhost:$(( start_port + i ))" &> /dev/null
      done

      local attempt=1
      local max_attempts=12
      declare -A node_ready

      while (( attempt <= max_attempts )); do
        local ready_count=0

        for (( i=0; i<total_nodes; i++ )); do
          local current_port=$(( start_port + i ))
          local target="localhost:${current_port}"
          local node_label="${prefix_name}$(( i + 1 ))"

          # Lewati node yang sudah berhasil online pada iterasi sebelumnya
          if [[ "${node_ready[$target]}" == "1" ]]; then
            ((ready_count++))
            continue
          fi

          adb connect "$target" &> /dev/null
          if adb devices | grep -qE "^${target}[[:space:]]+device$"; then
            log_ok "${target} sudah ONLINE (device)."
            node_ready["$target"]=1
            ((ready_count++))

            # *Bgdar : rencanan awal mau di pisah di command , tapi secaradefault juga akan bagus 
            # Catat ke log_setup_service_${category}.txt
            record_service_log "$category" "$node_label" "$current_port" "ONLINE"
            #  Matikan animasi agar lebih ringan
            optimize_android_performance "$target"
          fi
        done

        (( ready_count == total_nodes )) && break
        log_info "Menunggu booting... (${ready_count}/${total_nodes} node online - percobaan ${attempt}/${max_attempts})"
        sleep 5
        ((attempt++))
      done

      # Laporkan & catat node yang gagal online setelah melewati batas waktu
      for (( i=0; i<total_nodes; i++ )); do
        local current_port=$(( start_port + i ))
        local target="localhost:${current_port}"
        local node_label="${prefix_name}$(( i + 1 ))"

        if [[ "${node_ready[$target]}" != "1" ]]; then
          log_warn "${target} belum online setelah 60 detik. Cek 'docker logs' jika container berhenti."
          record_service_log "$category" "$node_label" "$current_port" "OFFLINE_TIMEOUT"
        fi
      done

      adb devices

      if (( total_nodes > 5 )); then
        log_warn "Terdeteksi ${total_nodes} node. Membuka terlalu banyak layar scrcpy sekaligus dapat membebani GPU/RAM host."
      fi

      echo ""
      read -rp "Apakah ingin membuka layar dengan scrcpy untuk semua node? (y/n): " ans_scrcpy
      if [[ "$ans_scrcpy" =~ ^[Yy]$ ]]; then
        if check_scrcpy; then
          for (( i=0; i<total_nodes; i++ )); do
            local target="localhost:$(( start_port + i ))"
            # Hanya jalankan scrcpy pada node yang sudah benar-benar online
            if [[ "${node_ready[$target]}" == "1" ]]; then
              log_info "Menjalankan scrcpy untuk ${target} (mode ringan)..."
              scrcpy -s "$target" --no-audio --max-fps=15 --video-bit-rate=1M &
            fi
          done
        fi
      fi
    fi
  fi
}

