# RK3588 RKNPU test assets

Source and inputs for the QEMU RK3588 RKNPU YOLOv8n functional test.

- `src/init/`: minimal guest init source.
- `src/yolov8/`: YOLOv8 inference application source.
- `kernel/`: validated kernel and config from the official Orange Pi image.
- `models/yolov8n/`: validated compiled model and labels.
- `images/`: validated inference input.
- `scripts/build-release.sh`: builds all release assets.

The kernel and config were extracted from the official Orange Pi Jammy 1.2.0
image. The script fetches Rockchip RKNN Runtime 2.3.2 from pinned commit
`42aa1d426c0a9e0869b6374edba009f7208a1926`, builds the application and init,
builds libjpeg-turbo 2.1.3, and packages a deterministic initramfs. Downloads
are checked by SHA-256.

```sh
./scripts/build-release.sh
(cd release && sha256sum -c SHA256SUMS)
```

The RKNN model remains a binary input because its exact source model and
conversion recipe are unavailable. Pushing a `v*` tag builds and publishes the
kernel, config, initramfs, and checksums as a GitHub Release.
