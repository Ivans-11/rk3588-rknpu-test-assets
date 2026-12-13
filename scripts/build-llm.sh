#!/bin/sh
set -eu

repo_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
build_dir=${BUILD_DIR:-$repo_dir/build}
release_dir=$repo_dir/release
downloads=$build_dir/downloads/llm
sources=$build_dir/llm-sources
rootfs=$build_dir/llm-rootfs
cc=${CC:-aarch64-linux-gnu-gcc}
cxx=${CXX:-aarch64-linux-gnu-g++}
runtime_rev=f5b58372437dc2ad9bd838a418c51735dc99d398
operators_rev=9535ae0c738b8629d76590eb9bc8d0ee27436513
model_rev=9a57998ce3864ae7373da1da3523f098f8543218
model_url=https://huggingface.co/nytopop/Qwen3-0.6B.w8a8/resolve/$model_rev

fetch()
{
    if test ! -f "$2"; then
        curl -fLsS --retry 3 "$1" -o "$2.tmp"
        mv "$2.tmp" "$2"
    fi
}

mkdir -p "$downloads/model" "$sources/runtime" "$sources/operators" \
    "$release_dir"
fetch "https://codeload.github.com/happyme531/open_rknpu2_lm_infer/tar.gz/$runtime_rev" \
    "$downloads/runtime.tar.gz"
fetch "https://codeload.github.com/happyme531/rknpu2_matmul_open/tar.gz/$operators_rev" \
    "$downloads/operators.tar.gz"
echo "84e99608ed53cfb98b9af181ae6bd6be94522096c29bd39681bb7654d7c7d31b  $downloads/runtime.tar.gz" | sha256sum -c -
echo "86682cde195859fec13c762ce805942b62f787af81ac84b8528704a5fd38460b  $downloads/operators.tar.gz" | sha256sum -c -
tar -xzf "$downloads/runtime.tar.gz" --strip-components=1 -C "$sources/runtime"
tar -xzf "$downloads/operators.tar.gz" --strip-components=1 -C "$sources/operators"
rm -f "$sources/runtime/.cargo/config.toml"
while read -r hash name; do
    fetch "$model_url/$name" "$downloads/model/$name"
done < "$repo_dir/models/qwen3/SHA256SUMS"
(cd "$downloads/model" && sha256sum -c "$repo_dir/models/qwen3/SHA256SUMS")

if ! rustup run 1.95.0 rustc --version >/dev/null 2>&1; then
    rustup toolchain install 1.95.0 --profile minimal
fi
rustup target add --toolchain 1.95.0 aarch64-unknown-linux-gnu
export RK_NPU_MATMUL_ROOT=$sources/operators
export CARGO_TARGET_DIR=${CARGO_TARGET_DIR:-$build_dir/llm-target}
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=$cc
export CC_aarch64_unknown_linux_gnu=$cc
export CXX_aarch64_unknown_linux_gnu=$cxx
(
    cd "$sources/runtime"
    cargo +1.95.0 build --release --locked --target aarch64-unknown-linux-gnu \
        --no-default-features --features model-qwen3 --bin open_rknpu2_lm_infer
    cargo +1.95.0 vendor --locked --respect-source-config "$sources/vendor" \
        > /dev/null
)
mkdir -p "$sources/runtime/.cargo"
cat > "$sources/runtime/.cargo/config.toml" <<'EOF'
[source.crates-io]
replace-with = "vendored-sources"
[source.vendored-sources]
directory = "../vendor"
EOF

rm -rf "$rootfs"
mkdir -p "$rootfs/proc" "$rootfs/sys" "$rootfs/dev" "$rootfs/tmp" \
    "$rootfs/lib" "$rootfs/model" "$rootfs/licenses"
"$cc" -O2 -static -s "$repo_dir/src/llm/init.c" -o "$rootfs/init"
install -m 0755 "$CARGO_TARGET_DIR/aarch64-unknown-linux-gnu/release/open_rknpu2_lm_infer" \
    "$rootfs/runtime"
for library in ld-linux-aarch64.so.1 libc.so.6 libm.so.6 \
    libstdc++.so.6 libgcc_s.so.1 libgomp.so.1; do
    install -m 0755 "$($cc -print-file-name=$library)" "$rootfs/lib/$library"
done
cp "$downloads/model/"* "$rootfs/model/"
python3 - "$rootfs/model/tokenizer.json" <<'PY'
import json, sys
from pathlib import Path
path = Path(sys.argv[1])
tokenizer = json.loads(path.read_text())
tokenizer['padding'] = None
tokenizer['truncation'] = None
path.write_text(json.dumps(tokenizer) + '\n')
PY
cp "$sources/runtime/LICENSE" "$rootfs/licenses/runtime.txt"
cp "$sources/runtime/THIRD_PARTY_NOTICES.md" "$rootfs/licenses/runtime-notices.md"
cp "$sources/operators/LICENSE" "$rootfs/licenses/operators.txt"
cp "$sources/operators/THIRD_PARTY_NOTICES.md" "$rootfs/licenses/operator-notices.md"
cp "$repo_dir/LICENSE" "$rootfs/licenses/model.txt"
cp "$repo_dir/src/llm/COPYING" "$rootfs/licenses/init.txt"
find "$rootfs" -exec touch -h -d @1728000000 {} +
(
    cd "$rootfs"
    find . -print0 | LC_ALL=C sort -z | \
        cpio --null --create --format=newc --reproducible --owner=0:0 \
        2>/dev/null | gzip -n -9 > \
        "$release_dir/rk3588-rknpu-qwen3-initramfs.cpio.gz"
)
# Preserve the exact runtime, operator and dependency sources with the binary.
mkdir -p "$sources/init"
cp -r "$repo_dir/src/llm/." "$sources/init/"
tar --sort=name --mtime=@1728000000 --owner=0 --group=0 --numeric-owner \
    -C "$sources" -cf - runtime operators vendor init | gzip -n -9 > \
    "$release_dir/rk3588-rknpu-llm-sources.tar.gz"
(
    cd "$release_dir"
    sha256sum rk3588-rknpu-qwen3-initramfs.cpio.gz \
        rk3588-rknpu-llm-sources.tar.gz
)
