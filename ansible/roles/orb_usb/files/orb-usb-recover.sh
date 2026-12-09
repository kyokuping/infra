#!/bin/bash
set -eu
orb=/usr/local/bin/orb
listing=$("$orb" usb list)
id=$(printf '%s\n' "$listing" | awk '$2 == "174c:2362" {n++; if ($NF != "attached") id=$1} END {if(n==1) print id}')
[[ -n "$id" ]] || exit 0
[[ "$id" =~ ^[[:xdigit:]]+$ ]] || exit 1
printf '%s attaching ASM236X %s\n' "$(date -Is 2>/dev/null || date)" "$id"
"$orb" usb attach "$id" --machine mac-mini-orbstack
