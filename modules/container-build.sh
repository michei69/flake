#!/usr/bin/env bash
set -euo pipefail

src=/srv/podman/src

build() {
  local name=$1
  local url=$2
  local dockerfile=${3:-}
  local dir=$src/$name

  if [ ! -d "$dir/.git" ]; then
    git clone --depth 1 "$url" "$dir"
  else
    git -C "$dir" pull --ff-only
  fi

  if [ -n "$dockerfile" ]; then
    podman build -t "localhost/$name:latest" -f "$dockerfile" "$dir"
  else
    podman build -t "localhost/$name:latest" "$dir"
  fi

  systemctl --user try-restart "$name.service" || true
}

build ripfetch https://github.com/michei69/ripfetch "$src/ripfetch.Dockerfile"
build chrome-api https://github.com/michei69/chrome-api
