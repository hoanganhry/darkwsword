# External DarkSword

Project external ESP + Aimbot cho game Unity IL2CPP trên iOS (17.x / 18.x / 26.x).

Gồm 4 phần:

| Thư mục | Nội dung |
|---|---|
| `core/` | Engine C++17 thuần (không phụ thuộc iOS): đọc memory, W2S, box, aim solver, pointer chain, config. Build + test được trên PC. |
| `ios/` | Gói Theos (tweak SpringBoard): overlay trong suốt vẽ ESP, menu nổi, lớp memory Mach (`task_for_pid`) + đường kernel-rw dự phòng. |
| `app/` | App riêng (Theos application): panel attach + chỉnh config + vòng FOV, xuất được `.ipa`. |
| `tools/` | `dump_analyzer.py` (dump.cs → schema/offset), `macho_inject.py` + `build_ipa.py` (đóng gói `.ipa`), 2 script build sẵn, `tests/`. |

---

## 1. Đã có gì trong bản này

**Engine (đã test pass toàn bộ trên máy):**
- `ds::Memory` – lớp trừu tượng: `FileMemory` (đọc dump offline), `KernelRWMemory` (kread/kwrite tự đăng ký), `MachMemory` (iOS).
- Tìm module trong process đích bằng cách đọc Mach-O header (`LC_SEGMENT_64` / `LC_ID_DYLIB`) → ra `UnityFramework` base + các segment.
- AOB scan có wildcard (`48 8B ?? E8`).
- Pointer chain: `UnityFramework+0x1234]0x10]0x28`.
- Đọc `List<T>` của IL2CPP (`0x10` items, `0x18` size), đọc string UTF-16 (`0x10` len, `0x14` data).
- Đọc entity: transform → position, dead, hp/hp_max, team, name, head.
- W2S + box (đã test: tâm màn hình, object bên trái, object sau lưng bị loại).
- Aimbot: chọn target gần tâm ngắm nhất trong FOV, smoothing theo dt, prediction, humanize (nhiễu deterministic), silent aim (ghi thẳng góc ngắm).
- Config `.cfg` dạng section/key, lưu/đọc từ menu.

**iOS:**
- Overlay window mức `UIWindowLevelAlert+100`, touch xuyên qua vùng ESP (chỉ menu nhận touch).
- Vẽ box 4 góc, thanh HP, tên, khoảng cách, line tới target, crosshair marker — CoreGraphics, 60fps (CADisplayLink).
- Menu nổi: bật/tắt ESP, aimbot, team check, tên, HP, khoảng cách, silent aim; slider FOV / smooth / max dist; nút Attach / Lưu; kéo thả, thu gọn.
- Memory: `task_for_pid` + `mach_vm_read_overwrite` / `mach_vm_write`; nếu fail thì dùng `DSRegisterKernelRW(kread, kwrite, kslide, uslide)`.

**App + đóng gói (bổ sung):**
- `app/`: panel điều khiển (attach, toggles, slider, vòng FOV, lưu config) → build ra `.ipa`.
- `tools/macho_inject.py`: chèn `LC_LOAD_DYLIB` vào Mach-O (thin + fat, in-place, giữ nguyên offset).
- `tools/build_ipa.py`: `inject` (nhét dylib vào IPA game) hoặc `pack` (`.app` → `.ipa`), giữ quyền `0755`, xoá `_CodeSignature`, đổi bundle id để cài song song.
- `tools/tests/test_inject.py`: 30 test (thin / fat / hết chỗ header / round-trip IPA / quyền file).
- Sửa lỗi: nút **Lưu** trước đây ghi đè file config và làm mất `[layout]` + `[camera]` → giờ merge, không mất offset.

## 2. Offset lấy từ dump của bạn

`tools/schema.slim.json` + `ios/darksword.cfg` đã điền sẵn:

| Field | Class | Offset |
|---|---|---|
| `transform_off` | `COW.GamePlay.Player.m_TransformObject` | `0x1288` |
| `dead_off` | `COW.GamePlay.AttackableEntity.<IsDead>k__BackingField` | `0x7C` |
| `name_off` | `COW.GamePlay.NetworkAIPawn.AIName` | `0x208` |
| `main_camera_transform` | `COW.GamePlay.Player.MainCameraTransform` | `0x3E8` |
| `pawn.transform` | `COW.GamePlay.NetworkAIPawn.FILAHBMFALB` | `0x228` |

Lưu ý: dump này field name bị obfuscate gần hết (`PGFGJKAEPBC`, `MHGFKKALMDK`...), nên **hp / team / bone đầu** không suy ra được từ tên. Ba cái đó phải calibrate runtime (xem `docs/calibration.md`), mình đã để sẵn key trong config.

## 3. Build

**Engine + test (chạy được ngay trên Linux/macOS):**
```bash
./build.sh
# -> build/test_core   (in "ALL PASS")
```

### Build ra APP (.ipa) — xem chi tiết `docs/BUILD_APP.md`

```bash
# cách 1 (khuyên dùng): nhét dylib vào IPA của game -> 1 app duy nhất có menu
./tools/build_inject_ipa.sh /duong/dan/COW.ipa
# -> build/COW-DarkSword.ipa

# cách 2: app riêng (panel điều khiển)
./tools/build_app_ipa.sh
# -> build/DarkSword.ipa
```

Cả 2 cần Theos + iOS SDK (macOS/Linux). Test bộ đóng gói không cần iPhone:
```bash
python3 tools/tests/test_inject.py    # 30 passed, 0 failed
```

**Tweak (cần Theos trên macOS/Linux):**
```bash
export THEOS=~/theos
cd ios
make clean package
# -> packages/com.darksword.external_1.0.0_iphoneos-arm64.deb
```

**Cài:**
```bash
scp packages/*.deb root@<ip-thiet-bi>:/var/root/
ssh root@<ip-thiet-bi> "dpkg -i /var/root/com.darksword.external_1.0.0_iphoneos-arm64.deb && killall SpringBoard"
# config:
ssh root@<ip-thiet-bi> "mkdir -p /var/jb/var/mobile/Library/Preferences/DarkSword"
scp ios/darksword.cfg root@<ip-thiet-bi>:/var/jb/var/mobile/Library/Preferences/DarkSword/
```

## 4. Hỗ trợ theo version iOS

Code có **2 đường lấy memory**, nên cùng 1 bản build chạy được nhiều kiểu máy:

| iOS | Cách lấy memory |
|---|---|
| 17.0 – 17.7 | `task_for_pid` (nếu máy đã jailbreak và tweak chạy với entitlement platform) — nếu bị chặn thì dùng kernel-rw |
| 18.0 – 18.7.1 | như trên; máy checkm8 (A11 trở xuống) thường dùng kernel-rw cho chắc |
| 26.0 – 26.0.1 | bắt buộc đường kernel-rw: bạn đăng ký `kread`/`kwrite` của primitive đang dùng, xem mục 5 |

Không có primitive thì app **vẫn chạy**, chỉ là đọc được 0 byte → menu hiện "khong lay duoc task port". Không có cách nào đọc memory process khác mà không có 1 trong 2 đường đó.

## 5. Cắm kernel rw (cho iOS 18/26)

Trong tweak của bạn (hoặc 1 dylib load trước), gọi 1 lần:

```objc
#import "DSMemoryIOS.h"

static BOOL my_kread(uint64_t kaddr, void *out, size_t n) {
    // goi ham read cua primitive ban dang dung
    return prim_read(kaddr, out, n);
}
static BOOL my_kwrite(uint64_t kaddr, const void *in, size_t n) {
    return prim_write(kaddr, in, n);
}

%ctor {
    DSRegisterKernelRW(my_kread, my_kwrite, kernel_slide, user_slide);
}
```

`user_slide` = địa chỉ thật - địa chỉ ảo của process game (nếu primitive của bạn đọc theo địa chỉ kernel-space thì để 0 và truyền thẳng địa chỉ user).

## 6. Cần calibrate thêm (3 chỗ, có hướng dẫn từng bước)

1. `game.list_chain` — chain tới danh sách entity.
2. `camera.vp_chain` hoặc `view_chain` + `proj_chain` + `pos_chain`.
3. `layout.hp_off` / `team_off` / `head_transform_off` / `tf_position`.

Chi tiết trong `docs/calibration.md` (có cách tìm bằng lldb/Frida + cách tự kiểm tra offset Transform).

## 7. Giới hạn đã biết

- Chưa có list-chain/camera-chain của riêng game → ESP chưa hiện gì cho tới khi bạn điền 3 mục ở trên.
- `tf_position = 0x90` là layout Transform phổ biến của Unity 2021/2022 arm64; máy bạn có thể khác → calibrate.
- Silent aim chỉ hoạt động khi có `aim.yaw_chain` / `aim.pitch_chain` (ghi vào góc ngắm của game). Không có thì aimbot chỉ tính toán + hiển thị, không tự bắn.
- Chưa có velocity nên prediction = 0 mặc định.
