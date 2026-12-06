/*
 * host_test.c — chạy lib trên Linux với stub để kiểm tra logic boot/lease.
 * KHÔNG phải bản build iOS: chỉ để xác nhận boot_proof, lease token, chuẩn hoá key
 * đúng như server Node mong đợi (test chéo 2 ngôn ngữ).
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include "../src/zkg_internal.h"
#include "../src/zkg_strings.h"

/* ---------------- keychain giả ---------------- */
static char kc_service[64][128];
static char kc_account[64][128];
static char kc_value[64][1024];
static int  kc_count = 0;

char *zkg_kc_get(const char *service, const char *account) {
    for (int i = 0; i < kc_count; i++) {
        if (!strcmp(kc_service[i], service) && !strcmp(kc_account[i], account)) {
            return strdup(kc_value[i]);
        }
    }
    return 0;
}
int zkg_kc_set(const char *service, const char *account, const char *value) {
    for (int i = 0; i < kc_count; i++) {
        if (!strcmp(kc_service[i], service) && !strcmp(kc_account[i], account)) {
            snprintf(kc_value[i], sizeof(kc_value[i]), "%s", value);
            return 0;
        }
    }
    snprintf(kc_service[kc_count], 128, "%s", service);
    snprintf(kc_account[kc_count], 128, "%s", account);
    snprintf(kc_value[kc_count], 1024, "%s", value);
    kc_count++;
    return 0;
}
int zkg_kc_delete(const char *service, const char *account) {
    (void)service; (void)account;
    return 0;
}

/* ---------------- thông tin thiết bị giả ---------------- */
char *zkg_device_model(void) { return strdup("iPhone14,5"); }
char *zkg_os_version(void) { return strdup("17.2"); }
char *zkg_idfv(void) { return strdup("11111111-2222-3333-4444-555555555555"); }

/* ---------------- JSON đọc tối giản (đủ cho test) ---------------- */
static int json_find(const char *json, const char *path, char *out, size_t cap) {
    char needle[128];
    snprintf(needle, sizeof(needle), "\"%s\":", path);
    const char *p = strstr(json, needle);
    if (!p) return 0;
    p += strlen(needle);
    if (*p == '"') {
        p++;
        size_t i = 0;
        while (*p && *p != '"' && i < cap - 1) out[i++] = *p++;
        out[i] = '\0';
        return 1;
    }
    size_t i = 0;
    while (*p && *p != ',' && *p != '}' && i < cap - 1) out[i++] = *p++;
    out[i] = '\0';
    return 1;
}
char *zkg_json_string(const char *json, const char *path) {
    char buf[1024];
    if (!json_find(json, path, buf, sizeof(buf))) return 0;
    return strdup(buf);
}
double zkg_json_number(const char *json, const char *path) {
    char buf[64];
    if (!json_find(json, path, buf, sizeof(buf))) return 0;
    return atof(buf);
}
int zkg_json_bool(const char *json, const char *path) {
    char buf[32];
    if (!json_find(json, path, buf, sizeof(buf))) return 0;
    return !strcmp(buf, "true");
}

void zkg_main_thread_call(void (*fn)(void *), void *ctx) { fn(ctx); }

/* ---------------- dyld + Mach-O giả ---------------- */
static unsigned char fake_image[512];

static void build_fake_macho(void) {
    memset(fake_image, 0, sizeof(fake_image));
    /* mach_header_64 */
    uint32_t *hdr = (uint32_t *)fake_image;
    hdr[0] = 0xfeedfacfu; /* magic */
    hdr[4] = 1;           /* ncmds */
    /* segment_command_64 bắt đầu ngay sau header (32 byte) */
    zkg_segment_command_64 *seg = (zkg_segment_command_64 *)(fake_image + 32);
    seg->cmd = ZKG_LC_SEGMENT_64;
    seg->cmdsize = sizeof(zkg_segment_command_64);
    memcpy(seg->segname, "__TEXT", 6);
    seg->fileoff = 0;
    seg->filesize = 64;
    for (int i = 32 + (int)sizeof(zkg_segment_command_64); i < 512; i++) fake_image[i] = (unsigned char)(i * 7);
}

uint32_t _dyld_image_count(void) { return 1; }
const char *_dyld_get_image_name(uint32_t i) { (void)i; return "/private/var/containers/App/App"; }
const void *_dyld_get_image_header(uint32_t i) { (void)i; return fake_image; }

typedef struct { const char *dli_fname; void *dli_fbase; const char *dli_sname; void *dli_saddr; } fake_dl_info;
int dladdr(const void *addr, fake_dl_info *info) {
    (void)addr;
    if (info) { info->dli_fname = "libZKGuard"; info->dli_fbase = fake_image; }
    return 1;
}

/* ---------------- HTTP giả ---------------- */
static char last_boot_body[2048];
static char last_attest_body[4096];
static int  attest_denied = 0;

char *zkg_http_post(const char *url, const char *body,
                    const char *ts, const char *nonce, const char *sig,
                    int timeout_seconds) {
    (void)ts; (void)nonce; (void)sig; (void)timeout_seconds;

    if (strstr(url, zkg_s(ZS_BOOT))) {
        snprintf(last_boot_body, sizeof(last_boot_body), "%s", body);
        return strdup("{\"ok\":true,\"boot_id\":\"BOOTID123\",\"challenge\":\"CHALLENGE456\",\"ttl\":180,\"server_time\":\"2026-12-06T00:00:00Z\"}");
    }
    if (strstr(url, zkg_s(ZS_ATTEST)) || strstr(url, zkg_s(ZS_HEARTBEAT))) {
        snprintf(last_attest_body, sizeof(last_attest_body), "%s", body);
        if (attest_denied) {
            return strdup("{\"ok\":true,\"allowed\":false,\"action\":\"lock\",\"code\":\"TAMPERED\",\"message\":\"bi chan\"}");
        }
        return strdup("{\"ok\":true,\"allowed\":true,\"action\":\"allow\",\"code\":\"OK\","
                      "\"lease\":90,\"lease_token\":\"z1.PAYLOAD.SIG\","
                      "\"policy\":{\"heartbeat_seconds\":30,\"offline_grace_seconds\":600}}");
    }
    return strdup("{\"ok\":true}");
}


/* ---------------- test ---------------- */
static int failures = 0;
#define EXPECT(cond, msg) do { \
    if (cond) printf("\xE2\x9C\x85 %s\n", msg); \
    else { printf("\xE2\x9D\x8C %s\n", msg); failures++; } \
} while (0)

int main(void) {
    build_fake_macho();

    ZKGConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.base_url = "https://test.local";
    cfg.client_secret = "SECRET_TEST";
    cfg.key = "pp-aaaa-bbbb-cccc-dddd";      /* cố tình viết thường */
    cfg.package_id = "PatchPro";
    cfg.app_version = "2.0.0";
    cfg.offline_grace_seconds = 600;

    int rc = ZKGInit(&cfg);
    EXPECT(rc == 0, "ZKGInit trả 0");

    ZKGState st = ZKGCheck();
    EXPECT(st == ZKGStateAllowed, "ZKGCheck -> Allowed");
    EXPECT(strcmp(ZKGLeaseToken(), "z1.PAYLOAD.SIG") == 0, "nhận được lease token từ server");
    EXPECT(ZKGLeaseValid() == 1, "ZKGLeaseValid = 1");

    /* key phải được chuẩn hoá IN HOA giống server */
    EXPECT(strstr(last_attest_body, "\"key\":\"PP-AAAA-BBBB-CCCC-DDDD\"") != 0,
           "key được chuẩn hoá IN HOA trước khi gửi");

    /* boot proof phải nằm trong attest và khớp HMAC tính độc lập */
    char expected[65];
    zkg_hmac_sha256_hex("SECRET_TEST", "boot|BOOTID123|CHALLENGE456|PP-AAAA-BBBB-CCCC-DDDD|"
                        "00000000-0000-0000-0000-000000000000", expected);
    /* install_id là ngẫu nhiên nên chỉ kiểm tra proof có mặt + đúng 64 hex */
    char *proof = zkg_json_string(last_attest_body, "boot_proof");
    EXPECT(proof && strlen(proof) == 64, "attest có boot_proof 64 hex");
    if (proof) free(proof);
    EXPECT(strstr(last_attest_body, "\"boot_id\":\"BOOTID123\"") != 0, "attest gửi kèm boot_id");

    /* boot_proof phải khớp với install_id thật trong body */
    char *install = zkg_json_string(last_attest_body, "install_id");
    if (install) {
        char msg[512];
        snprintf(msg, sizeof(msg), "boot|BOOTID123|CHALLENGE456|PP-AAAA-BBBB-CCCC-DDDD|%s", install);
        char expect2[65];
        zkg_hmac_sha256_hex("SECRET_TEST", msg, expect2);
        char *got = zkg_json_string(last_attest_body, "boot_proof");
        EXPECT(got && strcmp(got, expect2) == 0, "boot_proof khớp HMAC(secret, boot|id|challenge|key|install)");
        if (got) free(got);
        free(install);
    }

    /* bị từ chối -> vé phải bị xoá */
    attest_denied = 1;
    ZKGState st2 = ZKGCheck();
    EXPECT(st2 == ZKGStateTampered, "server TAMPERED -> state Tampered");
    EXPECT(strcmp(ZKGLeaseToken(), "") == 0, "bị từ chối thì vé rỗng");
    EXPECT(ZKGFeatureAllowed("menu") == 0, "ZKGFeatureAllowed = 0 khi bị khóa");

    /* đổi key tại chỗ */
    ZKGSetKey("pp-1111-2222-3333-4444");
    attest_denied = 0;
    ZKGState st3 = ZKGCheck();
    EXPECT(st3 == ZKGStateAllowed, "ZKGSetKey + ZKGCheck -> Allowed lại");
    EXPECT(strstr(last_attest_body, "\"key\":\"PP-1111-2222-3333-4444\"") != 0,
           "key mới cũng được chuẩn hoá");

    {
        char *install2 = zkg_json_string(last_attest_body, "install_id");
        char *proof2 = zkg_json_string(last_attest_body, "boot_proof");
        printf("CROSS:%s|%s\n", install2 ? install2 : "", proof2 ? proof2 : "");
        if (install2) free(install2);
        if (proof2) free(proof2);
    }

    printf("\n%s (%d lỗi)\n", failures ? "THAT BAI" : "TAT CA PASS", failures ? failures : 0);
    return failures ? 1 : 0;
}
