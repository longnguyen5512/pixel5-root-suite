# Pixel 5 (`redfin`) Android 17 Root, Hardening & Pixel Features Suite

Bộ tổng hợp repository, bản vá kernel, module Zygisk/LSPosed và hướng dẫn cấu hình hoàn chỉnh để ẩn root/custom ROM ổn định qua reboot, giữ Play Integrity / Duck Detector sạch và bật tính năng độc quyền (bao gồm Quick Share AirDrop) trên **Google Pixel 5 (`redfin`)**.

- **Thiết bị:** Google Pixel 5 (`redfin`), Snapdragon 765G (`ARMv8.2-A`, không có ARMv8.3 PAC)
- **ROM:** crDroid 13.1 / LineageOS 24 base (Android 17, API 37), `arm64-v8a`
- **Root:** KernelSU-Next v3.4.2-legacy-susfs + SUSFS + NeoZygisk + NoMount / Hybrid Mount VFS
- **Kernel tuỳ biến:** [`306kernels-redbull`](https://github.com/longnguyen5512/306kernels-redbull) (`4.19.325`, nhánh `17.0-pixel5`)

---

## 0. Cấu trúc Suite & Repository thành phần

```
pixel5-root-suite/
├── README.md                        ← tài liệu tổng hợp & hướng dẫn cài đặt
├── PIXEL5_MODULE_UPDATE_NOTES.md    ← checklist chi tiết trước khi update từng module
├── 306kernels-redbull/              ← Kernel 4.19.325 + KSU-Next + SUSFS + NoMount & Hybrid Mount VFS + SELinux/proc/af_unix patches
├── BRENE/                           ← Module ẩn ROM/root + Zygisk hook trong system_server
├── AlwaysStrong/                    ← Fork TEESimulator-RS + PIF (patch Android 17 keystore2)
├── SBrowserFix/                     ← Module LSPosed/Vector fix crash RenderThread Samsung Internet
├── RomFeatureHide/                  ← Module LSPosed/Vector ẩn feature/permission/package custom ROM
├── MorpheRootFix/                   ← Module LSPosed/Vector mở nhận diện root KernelSU cho Morphe Manager
├── Pixelify-Next/                   ← Module bật tính năng Pixel độc quyền (nhánh DEV, tối ưu arm64-v8a)
│   └── mosey-p8a/                   ← Submodule lồng: Quick Share AirDrop (wonder phy cfg80211 + mosey_vintf_patch)
├── vneid_persist/                   ← Module dọn prop lineage/adb_root (resetprop-rs) + VFS-pinned open_redirect
└── redbull_duck_hide_kpm/           ← KPatch-Next KPM ẩn root/Duck Detector + fallback NoMount/HybridMount VFS
```

| Thành phần | Repository | Nhánh chính | Vai trò |
|---|---|---|---|
| **Kernel** | [`longnguyen5512/306kernels-redbull`](https://github.com/longnguyen5512/306kernels-redbull) | `17.0-pixel5` | Kernel `4.19.325` + KernelSU-Next + SUSFS + NoMount (`CONFIG_NOMOUNT=y`) & Hybrid Mount (`CONFIG_HYBRIDMOUNT=y`) VFS built-in, mỗi lần boot chỉ kích hoạt driver khớp với metamodule đang cài; vá timing `selinux_hide` (2-slot double-hash không nhánh), tách `get_anon_bdev()`, cấp phát `mnt_alloc_id()` đơn điệu, dừng `init_rc_hook`/`vfs_read_hook` sau `post-fs-data`, spoof `/proc/version`, và đặt quyền `0600` cho `jdwp_allow_uids`/`adb_tls_port`. |
| **BRENE** | [`longnguyen5512/BRENE`](https://github.com/longnguyen5512/BRENE) | `pixel5-fix` | Ẩn đường dẫn/prop custom ROM + Zygisk hook trong `system_server` (`SettingsBinderProxy`, `ActivityBinderProxy`, `AccessibilityBinderProxy`) ẩn `adb_enabled`, `adb_wifi_enabled`, `development_settings_enabled`, lọc `"adb"` khỏi broadcast `USB_STATE` và giữ `ro.build.fingerprint` khớp với `Build.FINGERPRINT`. |
| **AlwaysStrong** | [`longnguyen5512/AlwaysStrong`](https://github.com/longnguyen5512/AlwaysStrong) | `main` | Fork của `Evokerr/AlwaysStrong` (TEESimulator-RS + PIF), bổ sung patch Android 17 (`vendor/teesimulator-rs-android17-keystore2.patch`) giữ nguyên chuỗi exception Rust gốc của `keystore2` (`Error::Rc(r#KEY_NOT_FOUND)`). |
| **SBrowserFix** | [`longnguyen5512/SBrowserFix`](https://github.com/longnguyen5512/SBrowserFix) | `main` | Module LSPosed / Vector (`com.fix.sbrowser`) ép `View.LAYER_TYPE_SOFTWARE` trên các Activity Settings của Samsung Internet để khắc phục lỗi crash `RenderThread` HWUI trên Android 17. |
| **RomFeatureHide** | [`longnguyen5512/romfeature-hide`](https://github.com/longnguyen5512/romfeature-hide) | `main` | Module LSPosed / Vector (`com.fix.romfeatures`) ẩn feature, permission và package custom ROM (`org.lineageos.*`, `org.omnirom.*`, ...) khỏi app bên thứ ba trong `system_server`, đồng thời giữ nguyên lookup cho chính UID của app đang khởi động. |
| **MorpheRootFix** | [`longnguyen5512/morphe-root-fix`](https://github.com/longnguyen5512/morphe-root-fix) | `main` | Module LSPosed / Vector (`com.fix.morphe`) hook `File.canExecute()` cho `/system/bin/su` & `/system/xbin/su` (và `RootInstaller.isDeviceRooted()`) giúp **Morphe Manager** (`app.morphe.manager`) nhận diện root KernelSU `su_compat` mà không cần sửa/ký lại APK gốc. |
| **Pixelify-Next** | [`longnguyen5512/Pixelify-Next`](https://github.com/longnguyen5512/Pixelify-Next) | `DEV` | Fork của `BasGame1/Pixelify-Next`; loại trừ `gms`/`vending`/`duckdetector` khỏi Zygisk spoof để không xung đột `AlwaysStrong`, tắt `GLOBAL_SPOOFING` và `ENABLE_DPS`, build `arm64-v8a` only kèm `mosey-p8a`. |
| **mosey-p8a** | [`longnguyen5512/mosey-p8a`](https://github.com/longnguyen5512/mosey-p8a) | `main` | Fork của `BasGame1/mosey-p8a`; chuyển `wonder_mosey_wild.c` sang `cfg80211` cho kernel `4.19.325`, patch 1619 lệnh `retaa` → `ret` trong `mosey_server`, chuẩn hoá `sepolicy.rule` cho `ksud`, và thêm `mosey_vintf_patch` lọc riêng `com.google.pixel.moseyservice`. |
| **vneid_persist** | [`longnguyen5512/vneid_persist`](https://github.com/longnguyen5512/vneid_persist) | `main` | Module KernelSU-Next + SuSFS + NoMount/HybridMount (`v2.8`) dùng `resetprop-rs --wait` (0% CPU futex) tự `--nuke` prop `lineage`/`adb_root`, đặt `init.svc.adbd=stopped`, chuẩn hoá `ro.build.display.id` (`release-keys`), tự động nhận diện NoMount hoặc Hybrid Mount VFS để áp dụng per-UID `--whiteout` (`*lineage*`/`*crdroid*`/`/system/addon.d`) cho `com.vnid`, giữ inode `open_redirect` cho `sepolicy.cil`/`file_contexts`/`Updater.xml` và kèm Action xoá cache verdict của VNeID. |
| **redbull_duck_hide_kpm** | [`longnguyen5512/redbull_duck_hide_kpm`](https://github.com/longnguyen5512/redbull_duck_hide_kpm) | `main` | KPatch-Next KPM (`v1.3.0`) chặn đường dẫn `/data/adb`/`su`/`/proc/kallsyms` & làm sạch hậu tố `uname` cho `uid >= 10000`, đồng thời có fallback backend `nomount` (`v23`) / `hybridmount` (`hm1`), chỉ dùng khi kernel không tích hợp sẵn và chọn theo metamodule đang cài. |

### Tự build lại Kernel (`306kernels-redbull`)

Dùng container build sẵn trong repo kernel — thư mục `306kernels-redbull/docker/` (macOS Apple Silicon / Linux):

```bash
cd 306kernels-redbull/docker && ./build.sh
```

File ZIP AnyKernel3 xuất ra tại `306kernels-redbull/docker/out/306kernels-redbull-*.zip`, flash qua Recovery:

```bash
adb reboot sideload
adb wait-for-sideload
adb sideload 306kernels-redbull/docker/out/306kernels-redbull-*.zip
```

### Tự build module LSPosed / Vector (`SBrowserFix`, `RomFeatureHide`, `MorpheRootFix`)

Yêu cầu Android SDK (platform `android-37.2`, đặt `sdk.dir` trong `local.properties` hoặc `$ANDROID_HOME`) và JDK 25 (`JAVA_HOME`; `release` được R8 minify theo `app/proguard-rules.pro`). Ba module đều là project Gradle Android chuẩn (module `app/`, libxposed API 102 qua `compileOnly`, cần Vector 2.2+), mở thẳng được bằng Android Studio:

```bash
cd RomFeatureHide && ./gradlew exportApk   # xuất RomFeatureHide.apk
cd SBrowserFix && ./gradlew exportApk      # xuất SBrowserFix.apk
cd MorpheRootFix && ./gradlew exportApk    # xuất MorpheRootFix.apk
```

---

## 1. Điểm vá & tối ưu cốt lõi

1. **Kernel (`306kernels-redbull`, `17.0-pixel5`)**:
   - `fs/susfs.c`: kiểm tra `if (old_bitmap)` trước 4 lệnh `kfree_rcu(old_bitmap, rcu)` để tránh kernel panic `NULL` dereference trên Linux `4.19`.
   - `drivers/kernelsu/feature/selinux_hide.c` + `security/selinux/*`: che bit `process:execmem` của `u:r:system_server:s0` cho `uid >= 10000` (giữ HMA-OSS chạy ổn định mà không lộ `DirtySepolicy`), ẩn `xposed_file`/`adbroot`, cân bằng timing `selinux_setprocattr`.
   - `drivers/kernelsu/runtime/boot_event.c` + `ksud_integration.c`: tắt `ksu_init_rc_hook` và `ksu_vfs_read_hook` ngay tại `on_post_fs_data()`.
   - `fs/proc/version.c` & `net/unix/af_unix.c`: spoof `/proc/version` theo `susfs` cho `uid >= 10000`, đổi quyền `jdwp_allow_uids`/`adb_tls_port` sang `0600` và ẩn port ADB trong `/proc/net/tcp*`.
   - `fs/nomount/`, `fs/hybridmount/`, `fs/vfs_provider.c` & `redbull*_defconfig`: tích hợp sẵn cả **NoMount** (`CONFIG_NOMOUNT=y`, protocol `23`) và **Hybrid Mount VFS** (`CONFIG_HYBRIDMOUNT=y`, `hm1`), nhưng mỗi lần boot **tối đa một driver hoạt động**: driver chỉ đăng ký khi module tương ứng (`nomount` / `hybrid_mount`) đã cài; không cài module nào thì cả hai đều tắt. Đổi metamodule không cần flash lại kernel.
2. **BRENE (`pixel5-fix`)**:
   - Không dùng `Hot Install` và `resetprop -c --force` (tránh treo máy trên Android 17).
   - Loại trừ `*/framework/*`, `*/overlay/*`, `*-res.apk`, `*idmap*`, `/data/resource-cache/*` khỏi `brene_sus_path_loop` (chỉ dùng `brene_sus_map`) để `app_zygote` không crash `JNI FatalError`.
   - Giữ nguyên `ro.build.fingerprint` gốc khớp với `Build.FINGERPRINT` (tránh cảnh báo `ro.build.fingerprint <> Build.FINGERPRINT: Drift` trên Duck Detector).
3. **RomFeatureHide (`com.fix.romfeatures`)**:
   - Hook `getPackagesForUid` bỏ qua lọc khi `uid == Binder.getCallingUid()` và trả `null` (thay vì `String[0]`) khi rỗng, giúp các app hệ thống (`org.lineageos.glimpse`, `org.lineageos.audiofx`, `org.lineageos.recorder`, `org.omnirom.logcat`) không bị `ArrayIndexOutOfBoundsException` trong `Settings.getPackageNameForUid()`.
4. **Quick Share AirDrop (`Pixelify-Next` / `mosey-p8a` cho Pixel 5)**:
   - `wonder_mosey_wild.c`: chuyển từ `mac80211` (không bật trong kernel `redbull`) sang `cfg80211` (`wiphy_new_nm(..., "wonder")` + `wiphy_register()`), biên dịch khớp kernel `4.19.325`.
   - `mosey_server`: patch 1619 lệnh ARMv8.3 PAC `retaa` → `ret` để chạy được trên Snapdragon 765G (`ARMv8.2-A`) không bị `SIGILL`.
   - `mosey_vintf_patch`: patch in-memory check `hasAidlInstance` trong `/system/bin/servicemanager` chỉ riêng cho `com.google.pixel.moseyservice` (giữ nguyên các HAL khác như `IAllocator@4.0`, tránh ANR Google Play Services).

---

## 2. Thứ tự cài đặt & Cấu hình chuẩn

1. **Flash Kernel** (`306kernels-redbull-*.zip`) qua `adb sideload`.
2. **Metamodule & Zygisk**:
   - Cài **NoMount** (hoặc `Hybrid Mount`) làm metamodule VFS; kernel tự kích hoạt driver tương ứng ngay khi cài và ở mỗi lần boot. Chỉ giữ 1 metamodule tại một thời điểm; muốn đổi thì gỡ metamodule cũ, **reboot** rồi cài metamodule mới.
   - Cài **NeoZygisk** (`zygisksu`) trước các module Zygisk khác.
3. **LSPosed / Vector & Ẩn App**:
   - Cài **Vector** (`zygisk_vector`, ví dụ `v2.2-3080`) — bật `config_hide_vector_injection=1` trong BRENE.
   - Cài **HMA-OSS** (sau NeoZygisk), tạo template ẩn root/Xposed cho app cần che (như `com.eltavine.duckdetector`).
   - **Cài đặt module LSPosed / Vector**:
     - Cài **RomFeatureHide.apk** (bật scope **System Framework** `android`), **SBrowserFix.apk** (bật scope **Samsung Internet**), và **MorpheRootFix.apk** (bật scope **Morphe** `app.morphe.manager`, kèm cấp quyền root cho `app.morphe.manager` trong KernelSU-Next Manager), sau đó reboot / force-stop app đích.
4. **BRENE & AlwaysStrong**:
   - Cài **BRENE** (`ksud module risk disable && ksud module install BRENE.zip && ksud module risk enable`).
   - Cài **AlwaysStrong [Inject]** (`tricky_store`), chạy Action để fetch `keybox.xml` + `pif.prop`, kiểm tra `/data/adb/tricky_store/boot_key.bin` không toàn `00` và thêm package cần attest vào `target.txt`.

> Xem thêm lưu ý chi tiết cho từng module tại [`PIXEL5_MODULE_UPDATE_NOTES.md`](./PIXEL5_MODULE_UPDATE_NOTES.md).

---

## 3. Lưu ý & Xử lý sự cố thường gặp

- **NoMount báo `Kernel not patched or module failed to load`**: kiểm tra `boot.img` không còn nhúng `redbull_duck_hide.kpm` bản `v1.2.0` trở xuống (gỡ hoặc patch lại bằng KPatch-Next), sau đó xoá cờ module tự tắt `su -c 'rm /data/adb/nomount/disable'` và reboot.
- **Cảnh báo `RKP map[3]=nubia` trên Duck Detector (`[✖ DANGER] TEE`)**: do `keybox.xml` công khai từ AlwaysStrong hiện là RKP cert của máy Nubia Tablet ký bởi `Droid CA3` (không thể sửa nội dung cert mà không hỏng chữ ký). Cần thay bằng keybox Google/Pixel riêng (bật `custom_keybox=1`) nếu muốn xử lý triệt để.
- **Lệch `ro.build.fingerprint <> Build.FINGERPRINT`**: đảm bảo không bật global spoofing của các module khác ghi đè `ro.build.fingerprint` khác với `Build.FINGERPRINT` trong framework.
- **Google Play Services treo khi dùng `mosey_vintf_patch`**: tuyệt đối không bypass toàn bộ `hasAidlInstance` trong `servicemanager` (sẽ làm `libgui` chờ `IAllocator` AIDL vô hạn); luôn dùng bản `mosey_vintf_patch` chỉ lọc `com.google.pixel.moseyservice`.

---

## 4. Clone trên mọi hệ điều hành (Linux / macOS / Windows)

> ⚠️ **Quan trọng:** Submodule kernel `306kernels-redbull` chứa các file chỉ khác nhau hoa/thường (ví dụ `xt_CONNMARK.h` và `xt_connmark.h`), nên **bắt buộc nằm trên filesystem phân biệt hoa/thường**. Các submodule còn lại chạy tốt trên mọi filesystem. Vì vậy **không** nên `git clone --recursive` thẳng trên macOS/Windows — kernel sẽ hỏng khi checkout. Chi tiết tham khảo [README của `306kernels-redbull`](https://github.com/longnguyen5512/306kernels-redbull/blob/17.0-pixel5/README.md).

### Linux (ext4/xfs/btrfs — mặc định phân biệt hoa/thường)

```bash
git clone --recursive -j8 https://github.com/longnguyen5512/pixel5-root-suite.git
```

### macOS (APFS mặc định KHÔNG phân biệt hoa/thường)

1. Clone suite và khởi tạo mọi submodule **trừ** kernel:
   ```bash
   git clone https://github.com/longnguyen5512/pixel5-root-suite.git
   cd pixel5-root-suite
   git -c submodule.306kernels-redbull.update=none submodule update --init --recursive
   ```
2. Tạo volume case-sensitive, mount vào đúng path của submodule kernel, rồi checkout kernel vào đó:
   ```bash
   # Tạo sparse image Case-sensitive APFS — vẫn dùng `hdiutil create` vì
   # `diskutil image create` hiện chỉ hỗ trợ APFS thường, không có tùy chọn case-sensitive.
   hdiutil create -size 20g -type SPARSE -fs "Case-sensitive APFS" -volname 306kernels-redbull 306kernels-redbull.sparseimage
   # Mount bằng diskutil (cú pháp `hdiutil attach -mountpoint -nobrowse` đã deprecated).
   diskutil image attach --mountPoint "$PWD/306kernels-redbull" --nobrowse 306kernels-redbull.sparseimage

   cd 306kernels-redbull
   git init -b 17.0-pixel5
   git remote add origin https://github.com/longnguyen5512/306kernels-redbull.git
   git fetch origin
   git checkout -b 17.0-pixel5 origin/17.0-pixel5
   cd ..
   ```
3. **Sau mỗi lần reboot máy**, mount lại trước khi build:
   ```bash
   diskutil image attach --mountPoint "$PWD/306kernels-redbull" --nobrowse 306kernels-redbull.sparseimage
   ```
   > Gỡ mount khi cần: `diskutil unmount "$PWD/306kernels-redbull"` (thêm `force` nếu đang bận).

> File `306kernels-redbull.sparseimage` nên để ngoài vùng commit (đưa vào `.gitignore` nếu đặt trong repo); chỉ phần **mount** chiếm path submodule `306kernels-redbull`.

### Windows

Khuyến nghị — clone toàn bộ trong **WSL2** (ext4, phân biệt hoa/thường):

```bash
wsl
git clone --recursive https://github.com/longnguyen5512/pixel5-root-suite.git
```

Nếu buộc phải ở NTFS, bật case-sensitive cho riêng thư mục kernel (shell **Administrator**) trước khi init:

```powershell
git clone https://github.com/longnguyen5512/pixel5-root-suite.git
cd pixel5-root-suite
git -c submodule.306kernels-redbull.update=none submodule update --init --recursive
mkdir 306kernels-redbull
fsutil file setCaseSensitiveInfo 306kernels-redbull enable
git submodule update --init 306kernels-redbull
```

### Cập nhật submodule

```bash
# Lấy đúng commit đã pin cho mọi submodule (giữ kernel trên volume case-sensitive của nó)
git submodule update --init --recursive

# Hoặc đẩy các submodule (trừ kernel) lên đầu nhánh tương ứng
git -c submodule.306kernels-redbull.update=none submodule update --remote --recursive
```

Hướng dẫn build kernel trên từng OS (Docker trên macOS, clang trên Linux/WSL2): xem [README của `306kernels-redbull`](https://github.com/longnguyen5512/306kernels-redbull/blob/17.0-pixel5/README.md).
