#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_ANSI_SH_LOADED:-}" ]] && return
_ANSI_SH_LOADED=1

# Definisi Warna ANSI
CYAN='\033[1;36m'
BLUE='\033[1;34m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
RED='\033[1;31m'
GRAY='\033[0;90m'
NC='\033[0m' # Reset Color

DIM='\033[2m'
BOLD='\033[1m'
