
#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_SCRCPY_TEMPLATE_SH_LOADED:-}" ]] && return
_SCRCPY_TEMPLATE_SH_LOADED=1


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

