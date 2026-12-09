#!/bin/bash

declare DOT=$HOME/dotfiles

cd "$(dirname "${BASH_SOURCE[0]}")" &&
  source "$DOT/utils/utils.sh"

create_repo_dir() {
  if [ ! -e "$HOME/repos" ]; then
    echo "Creating $HOME/repos ..."
    sudo mkdir $HOME/repos && sudo chown -R $(whoami): $HOME/repos
  fi
}

create_retroarch_dirs() {
  mkdir -p \
    "$HOME/Games/RetroArch/roms" \
    "$HOME/Games/RetroArch/saves" \
    "$HOME/Games/RetroArch/states" \
    "$HOME/Games/RetroArch/system" \
    "$HOME/Games/RetroArch/playlists" \
    "$HOME/Games/RetroArch/thumbnails"
}

main() {
  print_in_purple "\n • Create directory structure\n\n"
  create_repo_dir
  create_retroarch_dirs
}

