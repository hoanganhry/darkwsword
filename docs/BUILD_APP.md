# Build thành app (.ipa)

Có 3 đường ra "app". Chọn theo mục đích:

| Cách | Ra cái gì | Cần gì | ESP đè lên game? |
|---|---|---|---|
| **1. Inject dylib vào IPA của game** (khuyên dùng) | 1 file `.ipa` cài như app bình thường, mở game là có menu | Theos + iOS SDK (1 lần), IPA đã decrypt | ✅ có, vẽ ngay trong process game |
| 2. App riêng `app/` | `.ipa` app điều khiển: attach, chỉnh config, xem FOV | Theos + iOS SDK | ❌ (iOS không cho app này vẽ đè app khác) |
| 3. Tweak `ios/` | `.deb` cho máy jailbreak | Theos + jailbreak | ✅ |

Cách 1 là cách các bản "mod menu / app hack" vẫn làm: dylib được nạp vào chính
app game, nên overlay nằm cùng cửa sổ với game — không cần jailbreak, không cần
SpringBoard hook.

---

## Cách 1 — inject dylib vào IPA của game

### Bước 0: chuẩn bị
- **IPA đã decrypt** (App Store IPA bị mã hoá FairPlay, đọc memory sẽ ra rác).
  Nếu bạn có máy jailbreak: dùng `frida-ios-dump` / `bagbak` để lấy IPA decrypted.
- Máy build: macOS (hoặc Linux) + Theos + iOS SDK.
  ```bash
  bash -c "$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"
  export THEOS=~/theos
  ```

### Bước 1: build + inject (1 lệnh)
```bash
cd External-DarkSword
chmod +x tools/*.sh
./tools/build_inject_ipa.sh /duong/dan/COW.ipa
```

Lệnh này làm:
1. `cd ios && make` → ra `DarkSword.dylib`
2. copy dylib vào `Payload/COW.app/Frameworks/DarkSword.dylib`
3. thêm `LC_LOAD_DYLIB` vào binary chính (in-place, không đổi offset file)
4. xoá `_CodeSignature` cũ → đóng gói lại `.ipa`

Kết quả: `build/COW-DarkSword.ipa`

Tuỳ chọn:
```bash
./tools/build_inject_ipa.sh COW.ipa \
    --bundle-id com.darksword.cow \   # cài song song với bản gốc
    --name "COW DS"                   # tên hiện trên màn hình
```

### Bước 2: cài
- **TrollStore** (iOS 14.0–17.0): mở file `.ipa` bằng TrollStore → giữ được
  entitlement `task_for_pid-allow` → attach được.
- **Sideloadly / AltStore**: kéo `.ipa` vào, ký bằng Apple ID.
  ⚠️ Ký free chỉ có 7 ngày, và entitlement bị thay bằng entitlement của Apple ID
  → `task_for_pid` thường **fail** trên máy không jailbreak.
- Nếu tự ký bằng `ldid` (máy jailbreak):
  ```bash
  ldid -Sios/DarkSword.entitlements Payload/COW.app/COW
  ldid -Sios/DarkSword.entitlements Payload/COW.app/Frameworks/DarkSword.dylib
  ```

### Bước 3: chạy
Mở game → menu DarkSword hiện góc phải trên (kéo được).
Menu có: bật ESP / aimbot / team check / silent, slider FOV / smooth / max dist,
nút **Attach** và **Lưu**.

Lần đầu ESP sẽ trống vì 3 chỗ còn phải calibrate trên máy đang chạy game:
`list_chain`, `vp_chain`/`view_chain`/`proj_chain`, `hp_off`/`team_off`/`head_transform_off`.
Xem `docs/calibration.md` — điền xong là ESP lên.

---

## Cách 2 — app riêng (control panel)

```bash
./tools/build_app_ipa.sh
# -> build/DarkSword.ipa
```

App gồm:
- Nút **Attach** (tìm process theo `game.pid_name` hoặc `game.bundle_id`)
- Bật/tắt ESP, line, tên, HP, khoảng cách, skip dead, team check
- Bật aimbot, silent aim
- Slider FOV / smooth / max dist + vòng tròn FOV xem bằng mắt
- Nút **Lưu** (giữ nguyên các key `[layout]` / `[camera]`, không xoá offset)
- File config nằm trong `Documents/darksword.cfg` — sửa bằng Files app
  (`UIFileSharingEnabled` đã bật), hoặc AirDrop file vào app.

⚠️ Giới hạn thật của iOS: app **không thể vẽ đè lên app khác**. App này dùng để
attach / chỉnh / lưu config / kiểm tra offset; muốn ESP hiện trên game thì dùng
cách 1 (dylib nằm trong process game).

Entitlements (`app/DarkSword.entitlements`): `platform-application`,
`task_for_pid-allow`, `com.apple.private.cs.debugger`, `get-task-allow`.

---

## Cách 3 — tweak cho máy jailbreak

```bash
cd ios
make package
# -> com.darksword.external_1.0.0_iphoneos-arm64.deb
```
Cần jailbreak (Dopamine / palera1n / rootless). Overlay nằm ở SpringBoard,
hiện trên mọi app.

---

## iOS 17 / 18 / 26

| iOS | Lấy memory |
|---|---|
| 15 – 16.x (jailbreak) | `task_for_pid` chạy trực tiếp |
| 17.0 – 17.7 | `task_for_pid` nếu có entitlement + platform app; nếu fail → đường kernel-rw |
| 18.x | thường phải kernel-rw (primitive tự cắm) |
| 26.0 – 26.0.1 | bắt buộc kernel-rw |

Đường kernel-rw: gọi trước khi attach
```objc
DSRegisterKernelRW(kread_fn, kwrite_fn, kernel_slide, user_slide);
```
`kread/kwrite` là primitive bạn đang dùng (kfd / libkernrw / tự viết). Cùng một
bản build cho cả 2 đường — không cần build riêng.

---

## Không có Mac? Build bằng GitHub Actions

Repo đã có `.github/workflows/build-ipa.yml`:

1. Push project lên 1 repo GitHub (private cũng được).
2. Tab **Actions → build-ipa → Run workflow**.
3. Máy macOS của GitHub sẽ cài Theos, build và đưa `.ipa` vào **Artifacts**.

Muốn inject vào game: đặt file `game.ipa` (đã decrypt) vào repo, chạy workflow với
ô `ipa_path` = `game.ipa` → artifact `modded-ipa`.
⚠️ Repo private + file game chỉ để tạm, build xong nên xoá.

---

## Tool đi kèm

| File | Việc |
|---|---|
| `tools/macho_inject.py` | thêm `LC_LOAD_DYLIB` vào Mach-O (thin + fat), giữ nguyên offset |
| `tools/build_ipa.py` | `inject` (dylib → ipa) và `pack` (.app → .ipa) |
| `tools/build_app_ipa.sh` | theos build app → `.ipa` |
| `tools/build_inject_ipa.sh` | theos build dylib → inject → `.ipa` |
| `tools/tests/test_inject.py` | self-test: 30 check (thin/fat/no-space/round-trip ipa) |

Chạy test (không cần iPhone):
```bash
python3 tools/tests/test_inject.py
# 30 passed, 0 failed
```

Kiểm tra 1 binary đã có dylib chưa:
```bash
python3 tools/macho_inject.py --binary Payload/COW.app/COW --list
```

---

## Lỗi hay gặp

| Lỗi | Nghĩa | Cách xử |
|---|---|---|
| `no space for a new load command` | binary game không có header padding | dùng IPA khác, hoặc chèn bằng `optool`/Theos trên macOS |
| App crash ngay khi mở | sai entitlement / dylib không ký | ký lại cả app + dylib bằng `ldid -S` |
| `khong lay duoc task port` | thiếu `task_for_pid-allow` hoặc bị iOS chặn | TrollStore/jailbreak, hoặc cắm kernel-rw |
| ESP trống | chưa calibrate chain/offset | `docs/calibration.md` |
| Đọc được entity nhưng box sai | `tf_position` / `head_height` sai | calibrate lại 2 giá trị đó |
