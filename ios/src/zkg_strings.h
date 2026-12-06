/* zkg_strings.h — TỰ SINH bởi tools/gen-strings.py, đừng sửa tay */
#ifndef ZKG_STRINGS_H
#define ZKG_STRINGS_H
#include <stddef.h>

enum {
    ZS_ATTEST = 0,
    ZS_HEARTBEAT = 1,
    ZS_REPORT = 2,
    ZS_BOOT = 3,
    ZS_OK = 4,
    ZS_TAMPERED = 5,
    ZS_LEASE_EXPIRED = 6,
    ZS_OFFLINE = 7,
    ZS_OFFLINE_FIRST = 8,
    ZS_NO_URL = 9,
    ZS_BUILD_FAILED = 10,
    ZS_DENIED = 11,
    ZS_SELF_TAMPER = 12,
    ZS_BOOT_FAILED = 13,
    ZS_LEASE_MISSING = 14,
    ZS_SERVICE = 15,
    ZS_KC_INSTALL = 16,
    ZS_KC_DEVCODE = 17,
    ZS_KC_LEASE = 18,
    ZS_KC_SELFHASH = 19,
    ZS_F_LEASE_TOKEN = 20,
    ZS_F_BOOT_ID = 21,
    ZS_F_BOOT_PROOF = 22,
    ZS_F_CHALLENGE = 23,
    ZS_F_REQUIRE_BOOT = 24,
    ZS_F_ALLOWED = 25,
    ZS_F_ACTION = 26,
    ZS_F_CODE = 27,
    ZS_BOOT_MSG = 28,
    ZS_DYLD_INSERT = 29,
    ZS_DYLD_FW = 30,
    ZS_DYLD_LIB = 31,
    ZS_DYLD_FALLBACK = 32,
    ZS_JB_CYDIA = 33,
    ZS_JB_SUBSTRATE = 34,
    ZS_JB_SSHD = 35,
    ZS_JB_APT = 36,
    ZS_JB_JB_ROOT = 37,
    ZS_JB_HOOKER = 38,
    ZS_COUNT
};

/* Giải mã chuỗi id vào out (an toàn đa luồng, không dùng buffer tĩnh). */
void zkg_sd(int id, char *out, size_t cap);

/* Giải mã + trả buffer tĩnh theo luồng — chỉ dùng khi không lồng nhau. */
const char *zkg_s(int id);

#endif
