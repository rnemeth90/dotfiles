#!/bin/bash

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES_DIR" && source "utils/utils.sh"

_TOTAL_STEPS=9

# ─────────────────────────────────────────────

init_setup() {
  print_step 1 $_TOTAL_STEPS "Configuring OS"
  ./os/create_symbolic_links.sh
  ./os/create_dir_structure.sh
  print_success "OS setup complete."
}

shell_setup() {
  print_step 2 $_TOTAL_STEPS "Configuring shell"
  ./os/create_local_shellconfig.sh
  print_success "Shell config done"
}

install_package_managers() {
  print_step 3 $_TOTAL_STEPS "Installing package managers"
  if ! ./os/extensions_and_pkg_managers.sh; then
    print_warning "Package manager setup failed"
    return 1
  fi
  print_success "Package managers ready"
}

enable_multilib() {
  [[ -f /etc/arch-release ]] || return 0
  grep -qx 'steam' "$DOTFILES_DIR/os/arch/packages" || return 0

  if ! pacman-conf --repo-list | grep -qx 'multilib'; then
    local pacman_conf=/etc/pacman.conf
    if grep -Eq '^[[:space:]]*#[[:space:]]*\[multilib\][[:space:]]*$' "$pacman_conf"; then
      if ! sudo sed -i.bak -E \
        '/^[[:space:]]*#[[:space:]]*\[multilib\][[:space:]]*$/,/^[[:space:]]*\[/ {
          s|^[[:space:]]*#[[:space:]]*\[multilib\][[:space:]]*$|[multilib]|
          s|^[[:space:]]*#[[:space:]]*Include[[:space:]]*=[[:space:]]*/etc/pacman.d/mirrorlist[[:space:]]*$|Include = /etc/pacman.d/mirrorlist|
        }' "$pacman_conf"; then
        print_warning "Could not enable the multilib repository"
        return 1
      fi
    else
      printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' |
        sudo tee -a "$pacman_conf" >/dev/null || return 1
    fi
  fi

  if ! pacman-conf --repo-list | grep -qx 'multilib'; then
    print_warning "Could not enable the multilib repository"
    return 1
  fi
  print_success "Enabled multilib repository (required for Steam)"

  if ! sudo pacman -Syu --noconfirm >>"$LOG_FILE" 2>&1; then
    print_warning "Failed to synchronize and upgrade Arch repositories; see $LOG_FILE"
    return 1
  fi
}

install_packages_arch() {
  local packages=("$@")
  local total=${#packages[@]}
  local i=0
  local failures=0

  for pkg in "${packages[@]}"; do
    ((i++))
    printf "  %s  [%d/%d] %s\r" "$(_cyan "·")" "$i" "$total" "$pkg"
    if sudo pacman -S --noconfirm --needed "$pkg" >>"$LOG_FILE" 2>&1; then
      print_debug "pacman: $pkg"
    elif command -v yay >/dev/null 2>&1 && yay -S --noconfirm --needed "$pkg" >>"$LOG_FILE" 2>&1; then
      print_debug "yay: $pkg"
    else
      print_warning "Failed to install $pkg (pacman + yay)"
      ((failures++))
    fi
  done
  printf "%*s\r" 60 ""   # clear progress line
  if ((failures > 0)); then
    print_warning "Package installation failed for $failures of $total packages; see $LOG_FILE"
  fi
  print_success "Packages installed ($total packages)"
}

install_packages() {
  print_step 4 $_TOTAL_STEPS "Installing packages"

  if [[ "$OSTYPE" == "darwin"* ]]; then
    OS="mac"
  elif [[ -f /etc/debian_version ]]; then
    OS="debian"
  elif [[ -f /etc/arch-release ]]; then
    OS="arch"
  fi

  case "$OS" in
    mac)
      print_info "Installing Homebrew packages..."
      brew install $(cat "$DOTFILES_DIR/os/mac/packages") >>"$LOG_FILE" 2>&1
      print_success "Homebrew packages installed"
      ;;
    debian)
      print_info "Installing apt packages..."
      sudo apt update >>"$LOG_FILE" 2>&1
      sudo apt install -y $(cat "$DOTFILES_DIR/os/debian/packages") >>"$LOG_FILE" 2>&1
      print_success "Apt packages installed"
      ;;
    arch)
      print_info "Installing Arch packages..."
        # enable_multilib || return 1
        local packages=()
        mapfile -t packages < <(sed -E 's/^[[:space:]]+|[[:space:]]+$//g' "$DOTFILES_DIR/os/arch/packages" | grep -Ev '^(#|$)')
        install_packages_arch "${packages[@]}"
        ;;
    *)
      print_warning "Unknown OS — skipping package installation"
      ;;
  esac
}

setup_tlp() {
  [[ -f /etc/arch-release ]] || return 0

  print_section "TLP Battery Management"

  execute "sudo cp '$DOTFILES_DIR/os/arch/tlp.conf' /etc/tlp.conf" \
    "Installing TLP config"
  execute "sudo systemctl enable --now tlp && sudo systemctl restart tlp" \
    "Applying TLP config and enabling service"
}

setup_arch_system() {
  [[ -f /etc/arch-release ]] || return 0

  print_section "Arch System Configuration"

  local setup_user="${SUDO_USER:-$(id -un)}"
  local group groups_changed=0
  execute "sudo groupadd --force --system hackrf" "Ensuring the hackrf group exists"
  for group in audio video hackrf; do
    if ! id -nG "$setup_user" | tr ' ' '\n' | grep -Fxq "$group"; then
      if execute "sudo usermod -aG '$group' '$setup_user'" "Adding $setup_user to the $group group"; then
        groups_changed=1
      fi
    fi
  done
  ((groups_changed)) && print_info "Log out and back in for the group changes to take effect."

  execute "sudo cp '$DOTFILES_DIR/os/arch/etc/systemd/logind.conf' /etc/systemd/logind.conf" \
    "Installing logind.conf (lid-close suspend)"

  execute "sudo cp '$DOTFILES_DIR/os/arch/etc/X11/Xwrapper.config' /etc/X11/Xwrapper.config" \
    "Installing Xwrapper.config (allow startx from non-console sessions)"

  execute "sudo mkdir -p /etc/udev/rules.d && sudo cp '$DOTFILES_DIR/os/arch/etc/udev/rules.d/60-hackrf-access.rules' /etc/udev/rules.d/60-hackrf-access.rules && sudo udevadm control --reload-rules && sudo udevadm trigger --action=add --subsystem-match=usb --attr-match=idVendor=1d50 --attr-match=idProduct=6089" \
    "Installing HackRF USB access rule"

  execute "sudo mkdir -p /etc/xdg/reflector && sudo cp '$DOTFILES_DIR/os/arch/etc/xdg/reflector/reflector.conf' /etc/xdg/reflector/reflector.conf" \
    "Installing reflector mirror config"

  execute "sudo mkdir -p /etc/pacman.d/hooks && sudo cp '$DOTFILES_DIR/os/arch/etc/pacman.d/hooks/'*.hook /etc/pacman.d/hooks/" \
    "Installing pacman hooks"

  print_section "Enabling Services"

  execute "sudo systemctl enable --now NetworkManager" "NetworkManager"
  execute "sudo systemctl enable --now bluetooth"      "Bluetooth"
  execute "sudo systemctl enable --now reflector.timer" "Reflector (weekly mirror update)"
  execute "systemctl --user enable --now pipewire"      "Pipewire"
  execute "systemctl --user enable --now pipewire-pulse" "Pipewire-pulse"
}

git_config() {
  print_step 5 $_TOTAL_STEPS "Configuring git"
  ./git/create_local_gitconfig.sh
  print_success "Git config done"
}

github_ssh_setup() {
  print_step 6 $_TOTAL_STEPS "Configuring GitHub SSH access"
  # gh is already installed/authenticated and the SSH email already
  # collected by collect_github_prereqs, so this step normally runs
  # non-interactively; it only prompts if that pre-flight step was skipped.
  ./git/set_github_ssh_key.sh
  print_success "GitHub SSH access ready"
}

install_fonts() {
  print_step 7 $_TOTAL_STEPS "Installing fonts"
  ./os/common/fonts/fonts.sh >>"$LOG_FILE" 2>&1
  print_success "Fonts installed"
}

everything_else() {
  print_step 8 $_TOTAL_STEPS "Installing language toolchains"

  execute "./os/common/go.sh"    "Go tools"
  execute "./os/common/cargo.sh" "Rust/Cargo tools"
  # execute "./os/common/npm.sh"   "npm global packages"
  execute "./os/common/pip.sh"   "pip packages"

  if [[ -f /etc/debian_version ]]; then
    execute "./os/common/manual.sh" "Manual installs (Debian)"
  fi
}

# Collects everything GitHub-related up front (right after the sudo
# prompt) so the rest of setup.sh can run unattended: installs gh,
# authenticates it if needed, and grabs the email used for the SSH
# key generated later in github_ssh_setup.
collect_github_prereqs() {
  print_section "GitHub Setup"

  ensure_gh_installed || return 0

  if ! gh auth status &>/dev/null; then
    print_info "Authenticating gh CLI (required to auto-upload your SSH key)"
    gh auth login
  fi

  if gh auth status &>/dev/null; then
    print_success "gh CLI authenticated"
  else
    print_warning "gh CLI not authenticated — SSH key upload will fall back to a manual step later"
  fi

  if ssh -T git@github.com &>/dev/null; [[ $? -ne 1 ]]; then
    ask "Please provide an email address for your GitHub SSH key: " && printf "\n"
    export GITHUB_SSH_EMAIL="$(get_answer)"
  fi
}

main() {
  print_section "Dotfiles Setup"
  print_info "Log file: $LOG_FILE"

  sudo_keepalive
  collect_github_prereqs

  init_setup
  install_package_managers || return 1
  shell_setup
  install_packages || return 1
  setup_tlp
  setup_arch_system
  git_config
  github_ssh_setup
  install_fonts
  everything_else

  print_step 9 $_TOTAL_STEPS "Finalising"
  # shellcheck disable=SC1090
  source ~/.bashrc

  print_section "Setup Complete"
  print_success "Dotfiles installed successfully"
  print_warning "Remember to set your fonts with lxappearance"
  print_log_path
  print_duration
}

# Allow calling individual functions: ./setup.sh setup_tlp
"$@"

if [[ "$#" -eq 0 ]]; then
  main
fi
