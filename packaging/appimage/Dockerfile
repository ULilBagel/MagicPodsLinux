# Builds the MagicPods frontend and packs it, together with a prebuilt
# MagicPodsCore backend, into an AppImage.
#
# Do not run this directly, use ./build-appimage.sh from the repository root.
# It expects a named build context "backend" holding the output of
# Dockerfile.magicpodscore (target runtime_export_stage).
#
# Ubuntu 22.04 is used on purpose: it matches the backend image, and the
# AppImage then runs on any distribution with glibc 2.35 or newer.

FROM ubuntu:22.04 AS build_stage

ARG DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        desktop-file-utils \
        file \
        ninja-build \
        patchelf \
        python3-pip \
        zsync \
        # Build and runtime dependencies of the Qt binaries (needed so that
        # linuxdeploy can resolve and bundle them).
        libdbus-1-3 \
        libegl1 \
        libfontconfig1 \
        libfreetype6 \
        libgl-dev \
        libglib2.0-0 \
        libopengl0 \
        libvulkan-dev \
        libwayland-client0 \
        libwayland-cursor0 \
        libwayland-egl1 \
        libx11-xcb1 \
        libxcb-cursor0 \
        libxcb-glx0 \
        libxcb-icccm4 \
        libxcb-image0 \
        libxcb-keysyms1 \
        libxcb-randr0 \
        libxcb-render-util0 \
        libxcb-render0 \
        libxcb-shape0 \
        libxcb-shm0 \
        libxcb-sync1 \
        libxcb-xfixes0 \
        libxcb-xinerama0 \
        libxcb-xkb1 \
        libxcb1 \
        libxkbcommon-dev \
        libxkbcommon-x11-0 \
    && rm -rf /var/lib/apt/lists/*

# Qt from the official online repository. Upstream builds with 6.12.0.
ARG QT_VERSION=6.12.0
ARG AQT_VERSION=3.3.0
RUN python3 -m pip install --no-cache-dir "aqtinstall==${AQT_VERSION}" \
    && aqt install-qt linux desktop "${QT_VERSION}" linux_gcc_64 \
        -m qtwebsockets \
        -O /opt/qt
ENV QT_ROOT=/opt/qt/${QT_VERSION}/gcc_64

# Qt 6.12 needs CMake 3.25 or newer, Ubuntu 22.04 only ships 3.22.
ARG CMAKE_VERSION=3.31.6
RUN python3 -m pip install --no-cache-dir "cmake==${CMAKE_VERSION}"

# Packaging tools, pinned by release tag and checksum.
ARG LINUXDEPLOY_VERSION=1-alpha-20251107-1
ARG LINUXDEPLOY_SHA256=c20cd71e3a4e3b80c3483cef793cda3f4e990aca14014d23c544ca3ce1270b4d
ARG LINUXDEPLOY_QT_VERSION=1-alpha-20250213-1
ARG LINUXDEPLOY_QT_SHA256=15106be885c1c48a021198e7e1e9a48ce9d02a86dd0a1848f00bdbf3c1c92724
ARG APPIMAGETOOL_VERSION=1.9.1
ARG APPIMAGETOOL_SHA256=ed4ce84f0d9caff66f50bcca6ff6f35aae54ce8135408b3fa33abfc3cb384eb0
RUN set -eu; \
    fetch() { \
        curl -fsSL "$1" -o "$2"; \
        echo "$3  $2" | sha256sum -c -; \
        chmod +x "$2"; \
    }; \
    fetch "https://github.com/linuxdeploy/linuxdeploy/releases/download/${LINUXDEPLOY_VERSION}/linuxdeploy-x86_64.AppImage" \
        /usr/local/bin/linuxdeploy "${LINUXDEPLOY_SHA256}"; \
    fetch "https://github.com/linuxdeploy/linuxdeploy-plugin-qt/releases/download/${LINUXDEPLOY_QT_VERSION}/linuxdeploy-plugin-qt-x86_64.AppImage" \
        /usr/local/bin/linuxdeploy-plugin-qt "${LINUXDEPLOY_QT_SHA256}"; \
    fetch "https://github.com/AppImage/appimagetool/releases/download/${APPIMAGETOOL_VERSION}/appimagetool-x86_64.AppImage" \
        /usr/local/bin/appimagetool "${APPIMAGETOOL_SHA256}"

# There is no FUSE inside a container build, so the tools unpack themselves.
ENV APPIMAGE_EXTRACT_AND_RUN=1

# --- Frontend ---------------------------------------------------------------

COPY CMakeLists.txt /src/CMakeLists.txt
COPY src/app /src/src/app

RUN cmake -S /src -B /build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_PREFIX_PATH="${QT_ROOT}" \
    && cmake --build /build

# --- AppDir -----------------------------------------------------------------

COPY packaging/appimage/AppRun packaging/appimage/app.magicpods.desktop /packaging/

RUN set -eu; \
    cp /src/src/app/qml/assets/images/logo-512.png /packaging/app.magicpods.png; \
    export QMAKE="${QT_ROOT}/bin/qmake"; \
    export LD_LIBRARY_PATH="${QT_ROOT}/lib"; \
    export QML_SOURCES_PATHS=/src/src/app/qml; \
    export EXTRA_PLATFORM_PLUGINS="libqwayland.so"; \
    export EXTRA_QT_MODULES="svg;waylandcompositor"; \
    linuxdeploy \
        --appdir /AppDir \
        --executable /build/magicpods \
        --desktop-file /packaging/app.magicpods.desktop \
        --icon-file /packaging/app.magicpods.png \
        --plugin qt; \
    # Replace the generated launcher: its Qt hook forces a GTK2 platform
    # theme on GNOME/XFCE that is not part of the bundle.
    rm -rf /AppDir/AppRun /AppDir/AppRun.wrapped /AppDir/apprun-hooks; \
    install -m 755 /packaging/AppRun /AppDir/AppRun

# The backend is added after linuxdeploy so that its private libraries
# (bin/modules/lib, found through RPATH and MAGICPODSCORE_LIBDIR) are left
# exactly as Dockerfile.magicpodscore produced them.
COPY --from=backend /bin/modules /AppDir/usr/bin/modules

ARG UPDATE_INFORMATION=""
RUN set -eu; \
    VERSION="$(sed -n 's/^project(magicpods VERSION \([0-9.]*\).*/\1/p' /src/CMakeLists.txt)"; \
    test -n "$VERSION"; \
    test -x /AppDir/usr/bin/modules/magicpodscore; \
    export VERSION ARCH=x86_64; \
    mkdir /out; cd /out; \
    appimagetool ${UPDATE_INFORMATION:+--updateinformation "$UPDATE_INFORMATION"} \
        /AppDir "MagicPods-${VERSION}-x86_64.AppImage"

FROM scratch AS export_stage

COPY --from=build_stage /out/ /
