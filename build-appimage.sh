#!/bin/bash
# Builds dist/MagicPods-<version>-x86_64.AppImage inside containers.
# Needs only podman or docker (with buildx) on the host.
#
#   ./build-appimage.sh
#
# Optional environment:
#   CONTAINER_ENGINE     podman or docker (default: whichever is installed)
#   QT_VERSION           Qt version to build against (default: see Dockerfile)
#   UPDATE_INFORMATION   AppImage update information string to embed
#   BACKEND_DOCKERFILE   backend Dockerfile (default: Dockerfile.magicpodscore)

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="$SCRIPT_DIR/dist"
BACKEND_DIR="$SCRIPT_DIR/build/appimage-backend"

if [[ -z "${CONTAINER_ENGINE:-}" ]]; then
  if command -v podman >/dev/null 2>&1; then
    CONTAINER_ENGINE=podman
  elif command -v docker >/dev/null 2>&1; then
    CONTAINER_ENGINE=docker
  else
    echo "ERROR: podman or docker is required" >&2
    exit 1
  fi
fi

if [[ "$CONTAINER_ENGINE" == docker ]]; then
  BUILD=(docker buildx build)
else
  BUILD=("$CONTAINER_ENGINE" build)
fi

if [[ ! -f "$SCRIPT_DIR/src/modules/MagicPodsCore/CMakeLists.txt" ]]; then
  echo "ERROR: MagicPodsCore submodule is missing. Run:" >&2
  echo "  git submodule update --init --recursive" >&2
  exit 1
fi

EXTRA_ARGS=()
[[ -n "${QT_VERSION:-}" ]] && EXTRA_ARGS+=(--build-arg "QT_VERSION=$QT_VERSION")
[[ -n "${UPDATE_INFORMATION:-}" ]] && EXTRA_ARGS+=(--build-arg "UPDATE_INFORMATION=$UPDATE_INFORMATION")

echo "==> Building MagicPodsCore backend"
rm -rf "$BACKEND_DIR"
mkdir -p "$BACKEND_DIR"
"${BUILD[@]}" \
  -f "${BACKEND_DOCKERFILE:-$SCRIPT_DIR/Dockerfile.magicpodscore}" \
  --target runtime_export_stage \
  -o "type=local,dest=$BACKEND_DIR" \
  "$SCRIPT_DIR"

if [[ ! -f "$BACKEND_DIR/bin/modules/magicpodscore" ]]; then
  echo "ERROR: backend build did not produce bin/modules/magicpodscore" >&2
  exit 1
fi

echo "==> Building frontend and AppImage"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
"${BUILD[@]}" \
  -f "$SCRIPT_DIR/packaging/appimage/Dockerfile" \
  --target export_stage \
  --build-context "backend=$BACKEND_DIR" \
  "${EXTRA_ARGS[@]}" \
  -o "type=local,dest=$OUT_DIR" \
  "$SCRIPT_DIR"

chmod +x "$OUT_DIR"/*.AppImage
echo "==> Done:"
ls -lh "$OUT_DIR"
