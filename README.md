# RK3588 RKNPU test assets

Source and inputs for the QEMU RK3588 RKNPU YOLOv8n functional test.

- `src/init/`: minimal guest init source.
- `src/yolov8/`: YOLOv8 inference application source.
- `models/yolov8n/`: validated compiled model and labels.
- `images/`: validated inference input.
- `scripts/build-release.sh`: builds all release assets.

The script extracts the kernel from the official Orange Pi Jammy 1.2.0 image,
fetches Rockchip RKNN Runtime 2.3.2 from pinned commit
`42aa1d426c0a9e0869b6374edba009f7208a1926`, builds the application and init,
builds libjpeg-turbo 2.1.3, and packages a deterministic initramfs. Downloads
are checked by SHA-256.

```sh
ORANGEPI_ARCHIVE=/path/to/Orangepi5plus_1.2.0_ubuntu_jammy_server_linux6.1.43.7z \
    ./scripts/build-release.sh
(cd release && sha256sum -c SHA256SUMS)
```

Without `ORANGEPI_ARCHIVE`, the official image is downloaded automatically.
The RKNN model remains a binary input because its exact source model and
conversion recipe are unavailable. Pushing a `v*` tag builds and publishes the
kernel, config, initramfs, and checksums as a GitHub Release.
