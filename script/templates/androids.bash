
#!/usr/bin/env bash

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_ANDROID_TEMPLATE_SH_LOADED:-}" ]] && return
_ANDROID_TEMPLATE_SH_LOADED=1


#
# Kategori Script untuk Android di kelompokan di sini aja 
#

template_android_setup_magisk() {
  local node_name="${1:-android1}"
  local host_port="${2:-5555}"
  local serial_no="${3:-R58M91A2B3C}"
  local mac_address="${4:-02:42:ac:11:00:01}"

  # Deteksi otomatis GPU DRI di host (/dev/dri/renderD*)
  local gpu_mode="guest"
  local devices_block=""
  if [[ -d "/dev/dri" ]] && ls /dev/dri/renderD* &> /dev/null; then
    gpu_mode="host"
    devices_block=$'    devices:\n      - /dev/dri:/dev/dri'
  fi

  cat <<EOF
  ${node_name}:
    image: redroid/redroid:12.0.0_mindthegapps_houdini_magisk
    container_name: ${node_name}
    hostname: ${node_name}
    privileged: true
    mac_address: "${mac_address}"
${devices_block:+${devices_block}
}    volumes:
      - ./${node_name}-data:/data
    dns:
      - 1.1.1.1
      - 8.8.8.8
    networks:
      - net_${node_name}
    ports:
      - "127.0.0.1:${host_port}:5555"
    tmpfs:
      - /tmp:rw,noexec,nosuid,size=128m
    logging:
      driver: "json-file"
      options:
        max-size: "5m"
        max-file: "1"
    deploy:
      resources:
        limits:
          cpus: "1.5"
          memory: 2G
          pids: 4096
    command:
      - androidboot.redroid_width=540
      - androidboot.redroid_height=960
      - androidboot.redroid_fps=15
      - androidboot.redroid_dpi=160
      - androidboot.redroid_gpu_mode=${gpu_mode}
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


