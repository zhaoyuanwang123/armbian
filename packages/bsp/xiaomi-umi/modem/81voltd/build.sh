#!/bin/sh
# Build the 81voltd IMS Data service for the Xiaomi Mi 10 (umi) BSP.
#
# Needs a host (or sysroot) with: meson, ninja, pkg-config, gcc, and the
# development packages libmm-glib-dev libqmi-glib-dev libqrtr-dev
# libglib2.0-dev. qmic (https://github.com/linux-msm/qmic) must be in PATH;
# it generates qmi_imsd.c/h from imsd.qmi. Without qmic the build falls back
# to a copy that does not exist, so install it first:
#
#   git clone https://github.com/linux-msm/qmic && make -C qmic
#   export PATH=$PWD/qmic:$PATH
#
# Output: ../bin/81voltd (the binary installed by customize-image.sh).
set -eu

UPSTREAM="https://gitlab.com/flamingradian/81voltd.git"
COMMIT="57a5a7f6b88e08451bc674a605e03e82f81b8abb"
HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
OUT="$HERE/../bin/81voltd"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

git clone "$UPSTREAM" "$WORK/81voltd"
git -C "$WORK/81voltd" checkout -q "$COMMIT"

for p in "$HERE"/patches/*.patch; do
	echo "applying $(basename "$p")"
	git -C "$WORK/81voltd" apply --verbose "$p"
done

meson setup "$WORK/build" "$WORK/81voltd" --prefix=/usr --buildtype=release
ninja -C "$WORK/build"
install -Dm755 "$WORK/build/81voltd" "$OUT"
echo "installed $OUT"
