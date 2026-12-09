#!/usr/bin/env bash

set -euo pipefail

usage() {
  printf 'Usage: %s <source.asm|source.s> [-g]\n' "${0##*/}" >&2
}

if (($# < 1 || $# > 2)); then
  usage
  exit 2
fi

source_file=$1
debug=0
if (($# == 2)); then
  if [[ $2 == "-g" ]]; then
    debug=1
  else
    usage
    exit 2
  fi
fi

case "$source_file" in
  *.asm|*.s)
    output_file=${source_file%.*}
    ;;
  *.*)
    printf 'Unsupported source extension: %s\n' "$source_file" >&2
    exit 2
    ;;
  *)
    source_file="${source_file}.s"
    output_file=$1
    ;;
esac

if [[ -z "$output_file" ]]; then
  printf 'Invalid source filename: %s\n' "$source_file" >&2
  exit 2
fi
if [[ ! -f "$source_file" ]]; then
  printf 'Source file not found: %s\n' "$source_file" >&2
  exit 1
fi

object_file="${output_file}.o"
nasm -f elf64 "$source_file" -o "$object_file"
ld "$object_file" -o "$output_file"

if [[ "$output_file" != /* ]]; then
  output_file="./$output_file"
fi

if ((debug)); then
  exec gdb -q "$output_file"
fi
exec "$output_file"
