#!/usr/bin/env bash



SETUP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${SETUP_DIR}/script/ansi.bash"
source "${SETUP_DIR}/script/constan.bash"
source "${SETUP_DIR}/script/log.bash"
source "${SETUP_DIR}/script/check.bash"
source "${SETUP_DIR}/script/prompts.bash"
source "${SETUP_DIR}/script/record.bash"

source "${SETUP_DIR}/script/clean/android.bash"
source "${SETUP_DIR}/script/run/android.bash"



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

printf '%b\n'\
  ""\
  "${CYAN}${BOLD}   ____   ___   ____ _  _______ ____  ___ __________ ____${NC}" \
    "${CYAN}  |  _ \\ / _ \\ / ___| |/ / ____|  _ \\|_ _|__  / ____|  _ \\ ${SH_HI}${NC}" \
    "${BLUE}  | | | | | | | |   | ' /|  _| | |_) || |  / /|  _| | | | |${SH_HI}${NC}" \
    "${BLUE}  | |_| | |_| | |___| . \\| |___|  _ < | | / /_| |___| |_| |${SH_HI}${NC}" \
    "${BOLD}${BLUE}  |____/ \\___/ \\____|_|\\_\\_____|_| \\_\\___/____|_____|____/ ${SH_MD}${NC}" \
    "${GRAY}   ░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░${NC}" \
    "${GRAY}  :: Docker Projek by @Bgdar ::${NC}"


  echo ""


  echo -e "${BOLD}Penggunaan:${NC}"
  echo -e "  Ketik perintah di prompt atau jalankan via argumen (${GRAY}./setup.sh <cmd>${NC}):"
  echo ""
  echo -e "${GRAY}  +-----------------------------+---------------------------------------------------------------+${NC}"
  echo -e "  | ${GREEN}create-asm${NC} | ${GREEN}android-setup-magisk${NC}  | Setup N node Android 12 (Magisk + Houdini + GApps) & scrcpy   |"
  echo -e "  | ${CYAN}create-aws${NC} | ${CYAN}android-web-scrcpy${NC}    | Setup N node Android 14 + scrcpy-web (akses via browser)      |"
 echo -e "  | ${BLUE}start-asm${NC}  | ${BLUE}run-asm${NC}          | Jalankan ulang service Android Setup Magisk yang ada          |"
  echo -e "  | ${BLUE}start-aws${NC}  | ${BLUE}run-aws${NC}          | Jalankan ulang service Android Web Scrcpy yang ada            |"
  echo -e "  | ${YELLOW}stop-asm${NC}                    | Matikan semua service container Android Setup Magisk          |"
  echo -e "  | ${YELLOW}stop-aws${NC}                    | Matikan semua service container Android Web Scrcpy            |"
  echo -e "  | ${RED}clean-asm${NC}                   | Matikan & hapus permanen container + data Android Magisk      |"
  echo -e "  | ${RED}clean-aws${NC}                   | Matikan & hapus permanen container + data Android Web Scrcpy  |"
  echo -e "  | ${YELLOW}h${NC}  | ${YELLOW}help${NC}                | Tampilkan panel bantuan ini                                   |"
  echo -e "  | ${RED}exit${NC}| ${RED}quit${NC}                  | Keluar dari skrip                                             |"
  echo -e "${GRAY}  +-----------------------------+---------------------------------------------------------------+${NC}"
  echo ""
}


# ------- ARGUMENT INPUT 
# Mendukung eksekusi langsung via argumen CLI (misal: ./setup.sh asm)
if [[ -n "$1" ]]; then
  case "$1" in
    "-h"|"--help") show_help; exit 0 ;;
    "asm"|"android-setup-magisk") create_android_setup_magisk; exit 0 ;;
    "aws"|"android-web-scrcpy") create_android_web_scrcpy; exit 0 ;;
  "start-asm"|"run-asm") start_android_setup_magisk; exit 0 ;;
  "start-aws"|"run-aws")start_android_web_scrcpy; exit 0 ;;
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
    "h" | "help")show_help;;
    
    "create-asm"|"android-setup-magisk") create_android_setup_magisk;;
    "create-aws"|"android-web-scrcpy") create_android_web_scrcpy ;;
    
  "start-asm"|"run-asm")
    start_android_setup_magisk
    ;;
  "start-aws"|"run-aws")
    start_android_web_scrcpy
    ;;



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

