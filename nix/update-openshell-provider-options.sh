#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo"

# path:. includes new files before they are tracked by Git.
output=$(nix build path:.#openshell-provider-options \
  --no-link --print-out-paths --no-write-lock-file)
files=("$output"/nemoclaw-openshell-*.nix)
if [[ ${#files[@]} -ne 1 || ! -f ${files[0]} ]]; then
  printf 'Expected exactly one generated OpenShell provider module in %s\n' "$output" >&2
  exit 1
fi

mkdir -p nix/generated
install -m 644 "${files[0]}" nix/generated/openshell-provider.nix
printf 'Updated nix/generated/openshell-provider.nix\n'
