#!/bin/bash

declare DOT=$HOME/dotfiles

cd "$(dirname "${BASH_SOURCE[0]}")" &&
  source "$DOT/utils/utils.sh"

create_symlinks() {
    declare -a FILES_TO_SYMLINK=(
        "shell/bash_aliases.d"
        "shell/bash_aliases"
        "shell/bash_autocompletion"
        "shell/bash_exports"
        "shell/bash_options"
        "shell/bash_colors"
        "shell/bash_profile"
        "shell/bash_prompt"
        "shell/bashrc"
        "shell/curlrc"
        "shell/inputrc"
        "git/gitconfig"
        ".gdbinit"
        "conf/.Xresources"
        "conf/.xinitrc"
        "golang/cobra.yaml"
        "conf"
    )

    local sourceFile=""
    local targetFile=""
    local targetName=""

    for i in "${FILES_TO_SYMLINK[@]}"; do
        sourceFile="$(cd .. && pwd)/$i"
        targetName="$(basename "$i")"
        if [[ "$targetName" != .* ]]; then
            targetName=".$targetName"
        fi
        targetFile="$HOME/$targetName"

        if [ ! -e "$sourceFile" ]; then
            print_error "Source file '$sourceFile' does not exist."
            continue
        fi

        if [ ! -e "$targetFile" ]; then
            execute \
                "ln -fs $sourceFile $targetFile" \
                "$targetFile → $sourceFile"
        elif [ "$(readlink "$targetFile")" == "$sourceFile" ]; then
            print_success "$targetFile → $sourceFile"
        else
            ask_for_confirmation "'$targetFile' already exists. Do you want to overwrite it?"
            if answer_is_yes; then
                mv "$targetFile" "${targetFile}.bak"
                print_in_green "Backed up $targetFile to ${targetFile}.bak"
                execute \
                    "ln -fs $sourceFile $targetFile" \
                    "$targetFile → $sourceFile"
            else
                print_error "$targetFile → $sourceFile"
            fi
        fi
    done
}

create_bin_symlink() {
    local sourceDir="$(cd .. && pwd)/bin"
    local targetDir="$HOME/bin"

    if [ ! -e "$sourceDir" ]; then
        print_error "Source directory '$sourceDir' does not exist."
        return
    fi

    if [ ! -e "$targetDir" ]; then
        execute \
            "ln -fs $sourceDir $targetDir" \
            "$targetDir → $sourceDir"
    elif [ "$(readlink "$targetDir")" == "$sourceDir" ]; then
        print_success "$targetDir → $sourceDir"
    else
        ask_for_confirmation "'$targetDir' already exists. Do you want to overwrite it?"
        if answer_is_yes; then
            mv "$targetDir" "${targetDir}.bak"
            print_in_green "Backed up $targetDir to ${targetDir}.bak"
            execute \
                "ln -fs $sourceDir $targetDir" \
                "$targetDir → $sourceDir"
        else
            print_error "$targetDir → $sourceDir"
        fi
    fi
}

create_config_symlinks() {
    declare -a FILES_TO_SYMLINK=(
        "config/alacritty"
        "config/aria2"
        "config/atuin"
        "config/autostart"
        "config/bat"
        "config/terminator"
        "config/plank"
        "config/nvim"
        "config/nvim-lazy"
        "config/ranger"
        "config/i3"
        "config/neofetch"
        "config/mutt"
        "config/polybar"
        "config/rofi"
        "config/dunst"
        "config/picom"
        "config/tmux"
        "config/powershell"
        "config/dir_colors"
        "config/retroarch"
        "config/gnuradio"
        "config/copilot-system-prompt.md"
    )

    local sourceFile=""
    local targetFile=""

    # check if .config directory exists, if not create it
    if [ ! -d "$HOME/.config" ]; then
      mkdir -p "$HOME/.config"
      print_in_green "Created $HOME/.config directory"
    fi

    for i in "${FILES_TO_SYMLINK[@]}"; do
        sourceFile="$(cd .. && pwd)/$i"
        targetFile="$HOME/.config/$(basename "$i")"

        if [ ! -e "$sourceFile" ]; then
            print_error "Source file '$sourceFile' does not exist."
            continue
        fi

        if [ ! -e "$targetFile" ]; then
            execute \
                "ln -fs $sourceFile $targetFile" \
                "$targetFile → $sourceFile"
        elif [ "$(readlink "$targetFile")" == "$sourceFile" ]; then
            print_success "$targetFile → $sourceFile"
        else
            ask_for_confirmation "'$targetFile' already exists. Do you want to overwrite it?"
            if answer_is_yes; then
                mv "$targetFile" "${targetFile}.bak"
                print_in_green "Backed up $targetFile to ${targetFile}.bak"
                execute \
                    "ln -fs $sourceFile $targetFile" \
                    "$targetFile → $sourceFile"
            else
                print_error "$targetFile → $sourceFile"
            fi
        fi
    done
}

create_newsboat_config() {
    local sourceConfig="$(cd .. && pwd)/config/newsboat/config"
    local sourceUrls="$(cd .. && pwd)/config/newsboat/urls"
    local targetDir="$HOME/.newsboat"
    local targetConfig="$targetDir/config"
    local targetUrls="$targetDir/urls"

    if [ ! -d "$targetDir" ]; then
        mkdir -p "$targetDir"
        print_in_green "Created $targetDir directory"
    fi

    if [ ! -e "$sourceConfig" ]; then
        print_error "Source file '$sourceConfig' does not exist."
        return
    fi

    if [ ! -e "$targetConfig" ]; then
        execute \
            "cp -f $sourceConfig $targetConfig" \
            "$targetConfig ← $sourceConfig"
    elif diff -q "$sourceConfig" "$targetConfig" >/dev/null 2>&1; then
        print_success "$targetConfig → $sourceConfig"
    else
        ask_for_confirmation "'$targetConfig' already exists. Do you want to overwrite it?"
        if answer_is_yes; then
            cp -f "$sourceConfig" "$targetConfig"
            print_in_green "Updated $targetConfig from $sourceConfig"
        else
            print_error "$targetConfig → $sourceConfig"
        fi
    fi

    if [ ! -e "$sourceUrls" ]; then
        print_error "Source file '$sourceUrls' does not exist."
        return
    fi

    if [ ! -e "$targetUrls" ]; then
        execute \
            "cp -f $sourceUrls $targetUrls" \
            "$targetUrls ← $sourceUrls"
    elif diff -q "$sourceUrls" "$targetUrls" >/dev/null 2>&1; then
        print_success "$targetUrls → $sourceUrls"
    else
        ask_for_confirmation "'$targetUrls' already exists. Do you want to overwrite it?"
        if answer_is_yes; then
            cp -f "$sourceUrls" "$targetUrls"
            print_in_green "Updated $targetUrls from $sourceUrls"
        else
            print_error "$targetUrls → $sourceUrls"
        fi
    fi
}

main() {
    print_in_purple "\n • Creating symbolic links\n\n"
    create_symlinks "$@"

    print_in_purple "\n • Linking bin directory\n\n"
    create_bin_symlink "$@"

    print_in_purple "\n • Linking config directories\n\n"
    create_config_symlinks "$@"

    print_in_purple "\n • Installing Newsboat config\n\n"
    create_newsboat_config "$@"
}

main "$@"
