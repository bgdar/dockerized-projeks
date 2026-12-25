#!/usr/bin/env bash


LOG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${LOG_DIR}/ansi.bash"


[[ -n "${_LOG_SH_LOADED:-}" ]] && return
_LOG_SH_LOADED=1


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

