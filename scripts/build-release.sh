#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
build_dir=${BUILD_DIR:-$repo_dir/build}
release_dir=$repo_dir/release
archive_name=Orangepi5plus_1.2.0_ubuntu_jammy_server_linux6.1.43.7z
image_name=Orangepi5plus_1.2.0_ubuntu_jammy_server_linux6.1.43.img
archive=${ORANGEPI_ARCHIVE:-$build_dir/$archive_name}
sevenzip=${SEVENZIP:-7z}
cc=${CC:-aarch64-linux-gnu-gcc}
cxx=${CXX:-aarch64-linux-gnu-g++}
rknn_commit=42aa1d426c0a9e0869b6374edba009f7208a1926
rknn_base=https://raw.githubusercontent.com/airockchip/rknn-toolkit2/$rknn_commit/rknpu2
rknn_runtime=$build_dir/downloads/librknnrt.so
rknn_header=$build_dir/downloads/rknn_api.h
jpeg_archive=$build_dir/downloads/libjpeg-turbo-2.1.3.tar.gz
jpeg_source=$build_dir/libjpeg-turbo-2.1.3
jpeg_build=$build_dir/jpeg

require_command()
{
    command -v "$1" >/dev/null || {
        echo "missing command: $1" >&2
        exit 1
    }
}

check_hash()
{
    echo "$1  $2" | sha256sum -c -
}

for command in cmake cpio curl gzip mcopy parted sha256sum tar "$cc" "$cxx"; do
    require_command "$command"
done
require_command "$sevenzip"

mkdir -p "$build_dir/downloads" "$release_dir"
if test ! -f "$archive"; then
    require_command gdown
    gdown 1fT2WvroZ-e0-2tT4LbE379EMPrqUl-Iv -O "$archive"
fi
check_hash 8940d798ea2ed5082b8e3c9c4b5d03e3213493d53878bd973fa99499bf5b1dc1 "$archive"

rm -rf "$build_dir/orangepi" "$build_dir/app" "$jpeg_source" \
    "$jpeg_build" \
    "$build_dir/rootfs" "$release_dir"
mkdir -p "$build_dir/orangepi" "$build_dir/app" "$build_dir/rootfs" \
    "$release_dir"

"$sevenzip" x -y -o"$build_dir/orangepi" "$archive" "$image_name" >/dev/null
image=$build_dir/orangepi/$image_name
boot_offset=$(parted -sm "$image" unit B print | \
    awk -F: '$1 == "1" { sub(/B$/, "", $2); print $2 }')
mcopy -o -i "$image@@$boot_offset" ::/Image \
    "$release_dir/Image-6.1.43-rockchip-rk3588"
mcopy -o -i "$image@@$boot_offset" ::/config-6.1.43-rockchip-rk3588 \
    "$release_dir/config-6.1.43-rockchip-rk3588"
check_hash 23e766cb34bc26ebc4ca4361a2ee7041ce1264ba29b43e146f8030a9bb3e324f \
    "$release_dir/Image-6.1.43-rockchip-rk3588"
check_hash ece10db9b7148bf09838d4d2fcafb223d5ef76d5c54434aaaa40249218b45f28 \
    "$release_dir/config-6.1.43-rockchip-rk3588"
rm -rf "$build_dir/orangepi"

if test ! -f "$rknn_runtime"; then
    curl -L --fail --silent --show-error \
        "$rknn_base/runtime/Linux/librknn_api/aarch64/librknnrt.so" \
        -o "$rknn_runtime"
fi
if test ! -f "$rknn_header"; then
    curl -L --fail --silent --show-error \
        "$rknn_base/runtime/Linux/librknn_api/include/rknn_api.h" \
        -o "$rknn_header"
fi
check_hash d31fc19c85b85f6091b2bd0f6af9d962d5264a4e410bfb536402ec92bac738e8 \
    "$rknn_runtime"
check_hash c48e11a6f41b451a5fd1e4ad774ea60252d3d94f78bee9b21ea3d21b21deba9a \
    "$rknn_header"

if test ! -f "$jpeg_archive"; then
    curl -L --fail --silent --show-error \
        https://github.com/libjpeg-turbo/libjpeg-turbo/releases/download/2.1.3/libjpeg-turbo-2.1.3.tar.gz \
        -o "$jpeg_archive"
fi
check_hash 467b310903832b033fe56cd37720d1b73a6a3bd0171dbf6ff0b620385f4f76d0 \
    "$jpeg_archive"
tar -xzf "$jpeg_archive" -C "$build_dir"
cmake -S "$jpeg_source" -B "$jpeg_build" \
    -DCMAKE_SYSTEM_NAME=Linux \
    -DCMAKE_SYSTEM_PROCESSOR=aarch64 \
    -DCMAKE_C_COMPILER="$cc" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
    -DBUILD=20220602 \
    -DENABLE_SHARED=OFF \
    -DENABLE_STATIC=ON \
    -DWITH_SIMD=OFF \
    -DWITH_TURBOJPEG=ON
cmake --build "$jpeg_build" --target turbojpeg-static --parallel

cmake -S "$repo_dir/src/yolov8" -B "$build_dir/app" \
    -DCMAKE_SYSTEM_NAME=Linux \
    -DCMAKE_C_COMPILER="$cc" \
    -DCMAKE_CXX_COMPILER="$cxx" \
    -DCMAKE_BUILD_TYPE=Release \
    -DRKNN_INCLUDE_DIR="$build_dir/downloads" \
    -DRKNN_LIBRARY="$rknn_runtime" \
    -DJPEG_INCLUDE_DIR="$jpeg_source" \
    -DJPEG_LIBRARY="$jpeg_build/libturbojpeg.a"
cmake --build "$build_dir/app" --parallel

rootfs=$build_dir/rootfs
mkdir -p "$rootfs/dev" "$rootfs/proc" "$rootfs/sys" \
    "$rootfs/opt/yolov8/lib" "$rootfs/opt/yolov8/model" \
    "$rootfs/opt/yolov8/validation" "$rootfs/lib/aarch64-linux-gnu" \
    "$rootfs/usr/lib/aarch64-linux-gnu"
"$cc" -static -O2 -s "$repo_dir/src/init/init.c" -o "$rootfs/init"
install -m 0755 "$build_dir/app/rknn_yolov8_image" \
    "$rootfs/opt/yolov8/rknn_yolov8_image"
install -m 0755 "$rknn_runtime" \
    "$rootfs/opt/yolov8/lib/librknnrt.so"
install -m 0644 "$repo_dir/models/yolov8n/yolov8.rknn" \
    "$rootfs/opt/yolov8/model/yolov8.rknn"
install -m 0644 "$repo_dir/models/yolov8n/coco_80_labels_list.txt" \
    "$rootfs/opt/yolov8/model/coco_80_labels_list.txt"
install -m 0644 "$repo_dir/images/tennis-ball-close.jpg" \
    "$rootfs/opt/yolov8/validation/tennis-ball-close.jpg"

for library in ld-linux-aarch64.so.1 libc.so.6 libdl.so.2 libm.so.6 \
    libpthread.so.0; do
    source_path=$($cc -print-file-name=$library)
    install -m 0755 "$source_path" "$rootfs/lib/aarch64-linux-gnu/$library"
done
for library in libgcc_s.so.1 libstdc++.so.6; do
    source_path=$($cxx -print-file-name=$library)
    install -m 0755 "$source_path" \
        "$rootfs/usr/lib/aarch64-linux-gnu/$library"
done
ln -s aarch64-linux-gnu/ld-linux-aarch64.so.1 \
    "$rootfs/lib/ld-linux-aarch64.so.1"

find "$rootfs" -exec touch -h -d @1728000000 {} +
(
    cd "$rootfs"
    find . -print0 | LC_ALL=C sort -z | \
        cpio --null --create --format=newc --reproducible --owner=0:0 \
        2>/dev/null | gzip -n -9 > \
        "$release_dir/rk3588-rknpu-yolov8n-initramfs.cpio.gz"
)
(
    cd "$release_dir"
    sha256sum Image-6.1.43-rockchip-rk3588 \
        config-6.1.43-rockchip-rk3588 \
        rk3588-rknpu-yolov8n-initramfs.cpio.gz > SHA256SUMS
)
