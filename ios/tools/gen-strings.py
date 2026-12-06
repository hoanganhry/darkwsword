#!/usr/bin/env python3
# gen-strings.py — sinh zkg_strings.c/.h từ danh sách chuỗi cần che.
# Chạy: python3 tools/gen-strings.py
# Mỗi chuỗi được XOR với (key + i*7) => trong binary không còn plaintext,
# cracker không search được "TAMPERED" / "/api/security/attest" nữa.

import os

STRINGS = [
    # endpoint
    ("ZS_ATTEST", "/api/security/attest"),
    ("ZS_HEARTBEAT", "/api/security/heartbeat"),
    ("ZS_REPORT", "/api/security/report"),
    ("ZS_BOOT", "/api/security/boot"),
    # trạng thái / mã lỗi
    ("ZS_OK", "OK"),
    ("ZS_TAMPERED", "TAMPERED"),
    ("ZS_LEASE_EXPIRED", "LEASE_EXPIRED"),
    ("ZS_OFFLINE", "OFFLINE"),
    ("ZS_OFFLINE_FIRST", "OFFLINE_FIRST_RUN"),
    ("ZS_NO_URL", "NO_URL"),
    ("ZS_BUILD_FAILED", "BUILD_FAILED"),
    ("ZS_DENIED", "DENIED"),
    ("ZS_SELF_TAMPER", "SELF_TAMPER"),
    ("ZS_BOOT_FAILED", "BOOT_FAILED"),
    ("ZS_LEASE_MISSING", "LEASE_MISSING"),
    # keychain
    ("ZS_SERVICE", "com.zkguard.core"),
    ("ZS_KC_INSTALL", "install_id"),
    ("ZS_KC_DEVCODE", "device_code"),
    ("ZS_KC_LEASE", "lease"),
    ("ZS_KC_SELFHASH", "self_hash"),
    # json field
    ("ZS_F_LEASE_TOKEN", "lease_token"),
    ("ZS_F_BOOT_ID", "boot_id"),
    ("ZS_F_BOOT_PROOF", "boot_proof"),
    ("ZS_F_CHALLENGE", "challenge"),
    ("ZS_F_REQUIRE_BOOT", "require_boot"),
    ("ZS_F_ALLOWED", "allowed"),
    ("ZS_F_ACTION", "action"),
    ("ZS_F_CODE", "code"),
    # boot proof message
    ("ZS_BOOT_MSG", "boot|%s|%s|%s|%s"),
    # môi trường
    ("ZS_DYLD_INSERT", "DYLD_INSERT_LIBRARIES"),
    ("ZS_DYLD_FW", "DYLD_FRAMEWORK_PATH"),
    ("ZS_DYLD_LIB", "DYLD_LIBRARY_PATH"),
    ("ZS_DYLD_FALLBACK", "DYLD_FALLBACK_FRAMEWORK_PATH"),
    # dấu hiệu jailbreak (chuỗi nhạy cảm, che lại)
    ("ZS_JB_CYDIA", "/Applications/Cydia.app"),
    ("ZS_JB_SUBSTRATE", "/Library/MobileSubstrate"),
    ("ZS_JB_SSHD", "/usr/sbin/sshd"),
    ("ZS_JB_APT", "/etc/apt"),
    ("ZS_JB_JB_ROOT", "/var/jb"),
    ("ZS_JB_HOOKER", "/usr/lib/libhooker.dylib"),
]


def encode(s, key):
    return [ord(c) ^ ((key + i * 7) & 0xFF) for i, c in enumerate(s)]


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    src = os.path.join(here, "..", "src")

    h = ['/* zkg_strings.h — TỰ SINH bởi tools/gen-strings.py, đừng sửa tay */',
         '#ifndef ZKG_STRINGS_H', '#define ZKG_STRINGS_H', '#include <stddef.h>', '',
         'enum {']
    for i, (name, _) in enumerate(STRINGS):
        h.append(f"    {name} = {i},")
    h += ['    ZS_COUNT', '};', '',
          '/* Giải mã chuỗi id vào out (an toàn đa luồng, không dùng buffer tĩnh). */',
          'void zkg_sd(int id, char *out, size_t cap);', '',
          '/* Giải mã + trả buffer tĩnh theo luồng — chỉ dùng khi không lồng nhau. */',
          'const char *zkg_s(int id);', '',
          '#endif', '']

    c = ['/* zkg_strings.c — TỰ SINH bởi tools/gen-strings.py, đừng sửa tay */',
         '#include "zkg_strings.h"', '#include <stdint.h>', '']
    for i, (name, value) in enumerate(STRINGS):
        enc = encode(value, (i * 31 + 7) & 0xFF)
        data = ",".join(f"0x{b:02x}" for b in enc)
        c.append(f"static const unsigned char k_{name}[] = {{{data}}};")

    c += ['', 'typedef struct { unsigned char key; unsigned char len; const unsigned char *data; } zkg_obf;', '',
          'static const zkg_obf zkg_table[] = {']
    for i, (name, value) in enumerate(STRINGS):
        c.append(f"    {{ (unsigned char)0x{((i * 31 + 7) & 0xFF):02x}, {len(value)}, k_{name} }},")
    c += ['};', '',
          'void zkg_sd(int id, char *out, size_t cap) {',
          '    if (!out || cap == 0) return;',
          '    out[0] = \'\\0\';',
          '    if (id < 0 || id >= ZS_COUNT) return;',
          '    const zkg_obf *e = &zkg_table[id];',
          '    size_t n = e->len;',
          '    if (n >= cap) n = cap - 1;',
          '    for (size_t i = 0; i < n; i++) {',
          '        out[i] = (char)(e->data[i] ^ ((e->key + i * 7) & 0xFF));',
          '    }',
          '    out[n] = \'\\0\';',
          '}', '',
          'const char *zkg_s(int id) {',
          '    static __thread char buf[256];',
          '    zkg_sd(id, buf, sizeof(buf));',
          '    return buf;',
          '}', '']

    with open(os.path.join(src, "zkg_strings.h"), "w", encoding="utf-8") as f:
        f.write("\n".join(h))
    with open(os.path.join(src, "zkg_strings.c"), "w", encoding="utf-8") as f:
        f.write("\n".join(c))
    print(f"generated {len(STRINGS)} strings -> src/zkg_strings.c/.h")


if __name__ == "__main__":
    main()
