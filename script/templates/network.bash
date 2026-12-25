#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_NETWORK_TEMPLATE_SH_LOADED:-}" ]] && return
_NETWORK_TEMPLATE_SH_LOADED=1


template_isolated_network() {
  local node_name="$1"
  cat <<EOF
  net_${node_name}:
    driver: bridge
    driver_opts:
      com.docker.network.bridge.enable_icc: "false"
EOF
}
