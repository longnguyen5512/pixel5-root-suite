# AGENTS.md

This file provides guidance to Antigravity and other AI coding agents when working with code in this repository.

## What this repository is

`pixel5-root-suite` is the umbrella repository for a root-hiding, Play-Integrity and Pixel-features stack targeting one device: a **Google Pixel 5 (`redfin`, board `redbull`)**. Snapdragon 765G is ARMv8.2-A with **no ARMv8.3 PAC**. The ROM is crDroid 13.1 / LineageOS 24 (Android 17, API 37), arm64-v8a only. The root stack is KernelSU-Next v3.4.2-legacy-susfs, SUSFS, NeoZygisk, and NoMount or Hybrid Mount VFS.

This repo contains **no build code of its own**. It holds the canonical documentation plus git submodules that point at each component. The two canonical docs are in Vietnamese and are authoritative:

- `README.md`: overall architecture, the role of each component, the install order, and troubleshooting.
- `PIXEL5_MODULE_UPDATE_NOTES.md`: the patches that must be re-applied or preserved whenever a component is updated from upstream. **Read the relevant section before rebasing or updating any component.**

## Components (git submodules)

Defined in `.gitmodules`. Each submodule is a separate repo with its own `CLAUDE.md` / `AGENTS.md` describing how to build and what invariants to keep.

| Submodule path | Branch | Role |
|---|---|---|
| `306kernels-redbull` | `17.0-pixel5` | Linux 4.19.325 kernel + KSU-Next + SUSFS + NoMount/HybridMount |
| `BRENE` | `pixel5-fix` | KSU module: root/ROM hiding, prop spoof, `system_server` Zygisk hook |
| `AlwaysStrong` | `main` | TEESimulator-RS + PIF repackager (STRONG Play Integrity) |
| `SBrowserFix` | `main` | LSPosed/Vector module: Samsung Internet HWUI crash fix |
| `RomFeatureHide` | `main` | LSPosed/Vector module: hide custom-ROM features/packages |
| `Pixelify-Next` | `DEV` | Pixel-exclusive features module; contains `mosey-p8a` as a nested submodule |
| `Pixelify-Next/mosey-p8a` | `main` | Quick Share / AirDrop (`wonder` kernel module + `mosey_server`) — nested under Pixelify-Next |
| `vneid_persist` | `main` | LineageOS/adb_root prop nuker + per-UID VFS whiteouts |
| `redbull_duck_hide_kpm` | `main` | KPatch-Next KPM: root/mount stealth + NoMount/HM fallback |
| `MorpheRootFix` | `main` | LSPosed/Vector module: expose KernelSU root to Morphe Manager |

`MorpheRootFix` points at the `longnguyen5512/morphe-root-fix` repo.

> The component repos live **inside** this repository as submodules. The kernel (`306kernels-redbull`) is a case-sensitive APFS sparseimage mounted at its submodule path, because the Linux source has case-colliding filenames that a case-insensitive volume would corrupt — its `.sparseimage` file sits outside the repo and only the mount lives at the submodule path. The reference checkouts (`NeoZygisk`, `nomount`, `morphe-manager`, `morphe-patcher`) and the kernel Docker builder (`306kernels-redbull-docker`) stay separate, outside the suite.

## Common commands

```bash
# Clone everything
git clone --recursive https://github.com/longnguyen5512/pixel5-root-suite.git

# Populate / update submodules after a plain clone
git submodule update --init --recursive --remote
```

All building, testing, and flashing happen **inside the submodules** — see each one's `CLAUDE.md`. There is nothing to build or test at this level.

## Cross-cutting invariants

`PIXEL5_MODULE_UPDATE_NOTES.md` is the source of truth. The ones that span components:

- **Fingerprint consistency:** no component may overwrite `ro.build.fingerprint` with a value differing from the framework's `Build.FINGERPRINT`, or Duck Detector reports "Drift".
- **Never SUSFS-block `open()`** on `*/framework/*`, `*/overlay/*`, `*-res.apk`, `*idmap*`, or `/data/resource-cache/*` (use `sus_map` only) — otherwise `app_zygote` crashes with a JNI FatalError.
- **No spoofing overlap:** Pixelify must exclude `gms`, `vending`, and `duckdetector`, since AlwaysStrong owns attestation for them.
- **No ARMv8.3 PAC** in device binaries (765G is ARMv8.2-A); `mosey_server` has `retaa` patched to `ret`.
- **Kernel ↔ userspace coupling:** the kernel builds in NoMount (protocol `23`) and Hybrid Mount (`hm1`) and registers at most one per boot, the one whose KernelSU module is installed (`fs/vfs_provider.c`). `redbull_duck_hide_kpm` provides a fallback only on kernels with neither, using the same selection rules; `vneid_persist` probes both CLIs. Keep wire protocols and selection rules in sync across all three.
