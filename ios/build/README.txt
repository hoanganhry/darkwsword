Trong thư mục này có thư viện build sẵn (v2 — boot handshake + lease + self-hash):

    libZKGuard.a       arm64, máy thật (device)
    libZKGuard-sim.a   arm64 + x86_64, simulator

Đã kiểm tra: object bên trong là Mach-O arm64, archive có bảng __.SYMDEF đúng chuẩn Darwin,
link thử bằng linker Mach-O thành công, chỉ 18 hàm ZKG* được export.

Build lại khi bạn sửa source:

    macOS:  cd ios && ./build-ios.sh
    Linux:  cd ios && ZIG=/duong/dan/zig ./build-ios-linux.sh

Nhớ tăng cfg.app_version mỗi lần phát hành (self-hash baseline lưu theo version).
