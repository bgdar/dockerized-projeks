#!/usr/bin/env bash

CHECK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "${CHECK_DIR}/log.bash"

# Mencegah file di-load lebih dari sekali (Include Guard)
[[ -n "${_DOWNLOAD_SH_LOADED:-}" ]] && return
_DOWNLOAD_SH_LOADED=1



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

