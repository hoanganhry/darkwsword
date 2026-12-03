# Calibration - điền 3 chỗ còn thiếu

Dump.cs cho bạn **offset trong object**, nhưng không cho bạn **địa chỉ** (chain) vì địa chỉ chỉ tồn tại lúc game chạy.
Dưới đây là cách tìm từng cái, nhanh nhất trước → khó sau.

---

## 1. `game.list_chain` - danh sách entity

**Mục tiêu:** một chain resolve ra object `List<...>` (hoặc mảng) chứa con trỏ tới các entity.

Cách làm (chọn 1):

### a) Frida (nhanh nhất, cần frida-server trên máy)
```js
// tìm class COW.GamePlay.Player trong il2cpp
const il2cpp = Module.findExportByName("UnityFramework", "il2cpp_domain_get");
// nếu có il2cpp API: duyệt domain -> assembly -> class -> static fields
// static field nào là List<Player> thì đó chính là list bạn cần
```
Nếu chỉ có binary (không có API), dùng:

```js
// quét con trỏ tới object có vtable = class Player
const players = [];
Process.enumerateRanges('rw-').forEach(r => {
  const base = r.base, size = r.size;
  if (size > 64 * 1024 * 1024) return;
  Memory.scan(base, size, "00 00 00 00", { onMatch() {} }); // placeholder
});
```

### b) Cheat Engine / scan thủ công (không cần code)
1. Vào 1 trận có bot.
2. Scan HP (int) của bot → ra vài địa chỉ.
3. `Find out what accesses this address` → xem struct entity.
4. Từ 1 entity, scan con trỏ trỏ tới nó (`value = địa chỉ entity`, type 8 bytes) → ra chỗ chứa list.
5. Đi ngược lên 1-2 tầng nữa → ra 1 địa chỉ tĩnh (module + offset).

Ghi vào config, ví dụ:
```ini
[game]
list_chain = UnityFramework+0x2F1A2B0]0x20]0x18
```
Nghĩa là: `base + 0x2F1A2B0` → đọc con trỏ → `+0x20` → đọc con trỏ → `+0x18` = địa chỉ `List<T>`.

Kiểm tra: bật ESP, nếu `drawables.count` trong menu > 0 là chain đúng.

---

## 2. Camera

Cần ma trận view-projection để W2S. Ba cách, theo thứ tự dễ:

### a) Đọc thẳng VP matrix (nếu game cache sẵn)
Tìm trong memory: 16 float liên tiếp, thay đổi khi xoay camera. Cách nhanh: xoay camera 1 góc biết trước, dùng scan "changed value" trên vùng `rw-` của process (Frida/CE) với kiểu float, 16 giá trị.

Ghi:
```ini
[camera]
vp_chain = UnityFramework+0x...]0x...
```

### b) Đọc view + proj riêng
Unity `Camera.worldToCameraMatrix` (16 float) và `Camera.projectionMatrix` (16 float). Trong IL2CPP, 2 ma trận này nằm trong object `Camera` (native, không có trong dump.cs vì là C++).
```ini
view_chain = ...
proj_chain = ...
```
Engine tự nhân `proj * view`.

### c) Không đọc được ma trận
Engine vẫn chạy aim (tính góc từ vị trí camera + vector forward suy ra từ view matrix), nhưng ESP **không vẽ box** vì không có W2S. Khi đó bắt buộc phải có (a) hoặc (b).

Vị trí camera:
```ini
pos_chain = ...
```

---

## 3. `layout.*` - hp / team / bone đầu

Field bị obfuscate nên phải tìm bằng hành vi:

1. **HP**: vào trận, để bot bắn mình 1 phát; scan giá trị HP giảm. Với `Player`, HP thường nằm trong component con (không phải ngay `Player`), nên tìm địa chỉ HP rồi lùi về object entity để tính offset.
2. **Team**: scan giá trị 0/1/2, đổi khi vào team khác.
3. **Bone đầu**: tìm `Transform` có Y cao hơn transform gốc ~1.5m và di chuyển theo đầu. Cách khác: `Player.GetHeadTF()` là method → hook bằng Frida để xem nó trả về transform nào, rồi tìm field chứa transform đó (offset trong `Player`).

Điền:
```ini
[layout]
hp_off = 0x...
hp_max_off = 0x...
team_off = 0x...
head_transform_off = 0x...
```

### `tf_position` (offset Vector3 trong Unity Transform)
Mặc định `0x90`. Nếu ESP ra box lệch tít hoặc `drawables` toàn invalid:
1. Chọn 1 entity, đọc 200 byte đầu của Transform.
2. Tìm 3 float liên tiếp khớp toạ độ world của nhân vật (so với toạ độ hiển thị trong game).
3. Offset tìm được (thường 0x38 / 0x90 / 0xB0 tuỳ Unity version) → điền `tf_position`.

Kiểm tra nhanh: đứng yên, `pos_chain` đọc ra 3 số không đổi; đi bộ thì 2 số đổi liên tục, 1 số (Y) đổi khi nhảy.

---

## 4. Kernel rw cho iOS 18 / 26

`task_for_pid` bị chặn ở phần lớn máy mới. Đăng ký primitive:

```objc
%ctor {
    DSRegisterKernelRW(kread_fn, kwrite_fn, kslide, uslide);
}
```

- `kread_fn(uint64_t kaddr, void *out, size_t n)` trả `true/false`.
- `uslide`: nếu primitive nhận địa chỉ user-space trực tiếp thì để `0`; nếu nhận địa chỉ kernel-space thì truyền `user_slide = kaddr_cua_process - 0x100000000` (tuỳ primitive).

Sau khi đăng ký, menu sẽ hiện `attach <pid> | UnityFramework @ 0x...` thay vì "khong lay duoc task port".

---

## 5. Checklist trước khi báo "không chạy"

- [ ] `Attach` trong menu báo có pid + module base?
- [ ] `drawables.count` > 0?
- [ ] Box có bám theo nhân vật khi di chuyển?
- [ ] HP bar đổi khi bắn?
- [ ] Aim: bật FOV lớn (30-40°) để test trước, smooth = 1.

Nếu (1) ok mà (2) = 0 → sai `list_chain`.
Nếu (2) > 0 mà box không hiện → sai `vp_chain` hoặc `tf_position`.
Nếu box hiện nhưng lệch → `tf_position` sai.
