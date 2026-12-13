# RK3588 RKNPU test assets

Sources and build scripts for the QEMU RK3588 RKNPU YOLOv8n and Qwen3-0.6B
functional test images.

- `src/init/`: minimal guest init source.
- `src/yolov8/`: YOLOv8 inference application source.
- `src/llm/`: guest init for Qwen3-0.6B generation.
- `kernel/`: validated kernel and config from the official Orange Pi image.
- `models/yolov8n/`: validated compiled model and labels.
- `models/qwen3/`: checksums for the downloaded LLM checkpoint.
- `images/`: validated inference input.
- `scripts/build-release.sh`: builds all release assets.
- `scripts/build-llm.sh`: builds the LLM assets alone.

The kernel and config come from the official Orange Pi Jammy 1.2.0 image.
YOLOv8n uses Rockchip RKNN Runtime; Qwen3 uses `open_rknpu2_lm_infer` with
`rknpu2_matmul_open`. The scripts download pinned dependencies and weights,
check SHA-256 hashes, and build the initramfs images.

On Linux, install CMake, cpio, curl, Python 3, libclang development files,
pkg-config, native build tools, the AArch64 GCC/G++ cross toolchain and rustup.
Then build all assets (the script installs the required Rust toolchain):

```sh
./scripts/build-release.sh
(cd release && sha256sum -c SHA256SUMS)
```

Pushing a `v*` tag builds and publishes the kernel, config, both initramfs
images, LLM dependency sources and `SHA256SUMS` as a GitHub Release.

The RKNN model is retained as a binary input; its exact source model and
conversion recipe are unavailable. LLM component licenses and notices are
retained in its image and source archive.
