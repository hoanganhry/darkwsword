/* zkg_core.c — v2: máy trạng thái, boot handshake, attest, lease, tự kiểm tra */
#include "zkg_internal.h"
#include "zkg_strings.h"

#define ZKG_KC_INSTALL   ZS_KC_INSTALL
#define ZKG_KC_DEVCODE   ZS_KC_DEVCODE
#define ZKG_KC_LEASE     ZS_KC_LEASE
#define ZKG_KC_SELFHASH  ZS_KC_SELFHASH

static struct {
    int            initialized;
    char          *base_url;
    char          *client_secret;
    char          *key;
    char          *device_id;
    char          *package_id;
    char          *app_version;
    char          *module_name;
    int            heartbeat;
    int            grace;
    int            strict;
    int            enforce_on_launch;
    int            allow_offline_after_first;

    ZKGState       state;
    char           code[64];
    char           message[512];
    char           device_code[96];
    char           install_id[96];
    long long      lease_until;
    int            ever_ok;

    /* v2 */
    char           boot_id[64];
    char           boot_proof[128];
    char           lease_token[1024];
    char           self_hash[65];
    int            self_hash_ok;
    int            boot_attempted;

    ZKGBlockHandler handler;
    zkg_pthread_t  thread;
    volatile int   running;
    volatile int   thread_started;
    char           last_payload[8192];
} g;

/* ---------------- tiện ích ---------------- */

static char *zkg_dup(const char *s) {
    return s ? strdup(s) : 0;
}

static void zkg_copy(char *dst, size_t cap, const char *src) {
    if (!dst || cap == 0) return;
    if (!src) { dst[0] = '\0'; return; }
    strncpy(dst, src, cap - 1);
    dst[cap - 1] = '\0';
}

typedef struct {
    ZKGBlockHandler handler;
    ZKGState        state;
    char            code[64];
    char            message[512];
} zkg_block_ctx;

static void zkg_block_dispatch(void *raw);

static void zkg_set_state(ZKGState state, const char *code, const char *message) {
    ZKGState previous = g.state;
    g.state = state;
    if (code) zkg_copy(g.code, sizeof(g.code), code);
    else g.code[0] = '\0';
    if (message) zkg_copy(g.message, sizeof(g.message), message);
    else g.message[0] = '\0';

    /* vé chỉ sống khi đang được phép */
    if (state != ZKGStateAllowed) g.lease_token[0] = '\0';

    if (state != ZKGStateAllowed && state != ZKGStateUnknown &&
        (previous == ZKGStateAllowed || previous == ZKGStateUnknown) && g.handler) {
        zkg_block_ctx *ctx = (zkg_block_ctx *)malloc(sizeof(zkg_block_ctx));
        if (ctx) {
            ctx->handler = g.handler;
            ctx->state = state;
            zkg_copy(ctx->code, sizeof(ctx->code), g.code);
            zkg_copy(ctx->message, sizeof(ctx->message), g.message);
            zkg_main_thread_call(zkg_block_dispatch, ctx);
        }
    }
}

static void zkg_block_dispatch(void *raw) {
    zkg_block_ctx *ctx = (zkg_block_ctx *)raw;
    if (!ctx) return;
    if (ctx->handler) ctx->handler(ctx->state, ctx->code, ctx->message);
    free(ctx);
}

/* Chuẩn hoá key giống server: IN HOA, bỏ khoảng trắng.
 * Bắt buộc phải giống thì boot_proof mới khớp. */
static char *zkg_norm_key(const char *key) {
    if (!key) return 0;
    size_t n = strlen(key);
    char *out = (char *)malloc(n + 1);
    if (!out) return 0;
    size_t j = 0;
    for (size_t i = 0; i < n; i++) {
        char c = key[i];
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n') continue;
        if (c >= 'a' && c <= 'z') c = (char)(c - 32);
        out[j++] = c;
    }
    out[j] = '\0';
    return out;
}

/* ---------------- identity ---------------- */

static void zkg_ensure_identity(void) {
    char *install = zkg_kc_get(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_INSTALL));
    if (install && install[0]) {
        zkg_copy(g.install_id, sizeof(g.install_id), install);
        free(install);
    } else {
        zkg_sb sb;
        zkg_sb_init(&sb, 256);
        char *idfv = zkg_idfv();
        if (idfv && idfv[0]) {
            /* Keep the server identity stable across reinstalls/signing changes
             * when the Keychain item is unavailable. IDFV is vendor-scoped,
             * and is not a device UDID. */
            zkg_sb_appendf(&sb, "zkg-install-v2|%s", idfv);
        } else {
            char *model = zkg_device_model();
            long now = time(0);
            zkg_sb_appendf(&sb, "zkg-install-v2|%s|%ld|%ld",
                           model ? model : "?", now, (long)(size_t)&g);
            if (model) free(model);
        }
        char hex[65];
        zkg_sha256_hex(sb.buf ? sb.buf : "seed", sb.buf ? strlen(sb.buf) : 4, hex);
        snprintf(g.install_id, sizeof(g.install_id), "%.8s-%.4s-%.4s-%.4s-%.12s",
                 hex, hex + 8, hex + 12, hex + 16, hex + 20);
        zkg_kc_set(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_INSTALL), g.install_id);
        if (idfv) free(idfv);
        zkg_sb_free(&sb);
    }

    char *device = zkg_kc_get(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_DEVCODE));
    if (device && device[0]) {
        zkg_copy(g.device_code, sizeof(g.device_code), device);
        free(device);
    } else {
        g.device_code[0] = '\0';
    }

    if (!g.device_code[0] && g.device_id && g.device_id[0] &&
        strlen(g.device_id) < sizeof(g.device_code)) {
        zkg_copy(g.device_code, sizeof(g.device_code), g.device_id);
    }
}

static void zkg_load_lease(void) {
    char *raw = zkg_kc_get(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_LEASE));
    if (!raw) return;
    /* định dạng: until|state|code|token */
    long long until = 0;
    int state = 0;
    char code[64] = {0};
    char token[1024] = {0};

    char key_hash[65] = {0};
    char stored_hash[65] = {0};
    if (g.key && g.key[0]) zkg_sha256_hex(g.key, strlen(g.key), key_hash);
    int parsed = sscanf(raw, "v2|%64[^|]|%lld|%d|%63[^|]|%1023[^\n]",
                        stored_hash, &until, &state, code, token);
    free(raw);

    if (parsed < 5 || !key_hash[0] || strcmp(stored_hash, key_hash) != 0) return;
    g.lease_until = until;
    if (until > time(0) && state == (int)ZKGStateAllowed) {
        g.state = ZKGStateAllowed;
        g.ever_ok = 1;
        zkg_copy(g.lease_token, sizeof(g.lease_token), token);
    }
}

static void zkg_save_lease(void) {
    if (!g.key || !g.key[0]) return;
    char key_hash[65] = {0};
    zkg_sha256_hex(g.key, strlen(g.key), key_hash);
    char buf[1400];
    snprintf(buf, sizeof(buf), "v2|%s|%lld|%d|%s|%s",
             key_hash, g.lease_until, (int)g.state, g.code, g.lease_token);
    zkg_kc_set(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_LEASE), buf);
}

/* ---------------- integrity ---------------- */

static int zkg_system_image(const char *path) {
    if (!path) return 1;
    return strncmp(path, "/System/", 8) == 0 ||
           strncmp(path, "/usr/lib/", 9) == 0 ||
           strncmp(path, "/usr/libexec/", 13) == 0 ||
           strncmp(path, "/Library/Apple/", 15) == 0;
}

static void zkg_build_integrity(zkg_sb *sb) {
    char host_hash[65] = {0};
    char self_hash[65] = {0};

    const void *host = zkg_main_image_header();
    const void *self = zkg_self_image_header();

    if (zkg_text_hash(host, host_hash) != 0) host_hash[0] = '\0';
    if (zkg_text_hash(self, self_hash) != 0) self_hash[0] = '\0';

    zkg_sb_append(sb, "{");
    zkg_sb_append(sb, "\"host_text_sha256\":");
    zkg_sb_json_string(sb, host_hash);
    zkg_sb_append(sb, ",\"self_text_sha256\":");
    zkg_sb_json_string(sb, self_hash);
    zkg_sb_appendf(sb, ",\"code_signature\":%s", zkg_has_code_signature(host) ? "true" : "false");
    zkg_sb_appendf(sb, ",\"cryptid\":%d", zkg_cryptid(host));
    zkg_sb_appendf(sb, ",\"jailbroken\":%s", zkg_is_jailbroken() ? "true" : "false");
    zkg_sb_appendf(sb, ",\"debugged\":%s", zkg_is_debugged() ? "true" : "false");
    zkg_sb_appendf(sb, ",\"env_injection\":%s", zkg_env_injection() ? "true" : "false");

    /* v2: hash thư viện tự tính lại tại chỗ — lệch với lần chạy đầu = lib bị vá */
    zkg_sb_appendf(sb, ",\"self_hash_stable\":%s", g.self_hash_ok ? "true" : "false");

    zkg_sb_append(sb, ",\"images\":[");
    uint32_t count = _dyld_image_count();
    int written = 0;
    for (uint32_t i = 0; i < count; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name || zkg_system_image(name)) continue;
        if (written > 0) zkg_sb_append(sb, ",");
        zkg_sb_json_string(sb, name);
        written++;
        if (written >= 120) break;
    }
    zkg_sb_append(sb, "]}");
}

/**
 * Tự kiểm tra: hash __TEXT của chính thư viện phải ổn định giữa các lần chạy.
 * Kẻ vá lib (đổi 1 byte) sẽ làm hash đổi -> self_hash_stable = false -> server xử lý.
 * Lưu kèm app_version để bản cập nhật hợp lệ không bị báo nhầm.
 */
static void zkg_selfcheck(void) {
    char hash[65] = {0};
    g.self_hash_ok = 1;
    if (zkg_text_hash(zkg_self_image_header(), hash) != 0) return;

    char stored[256] = {0};
    char *raw = zkg_kc_get(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_SELFHASH));
    if (raw) {
        zkg_copy(stored, sizeof(stored), raw);
        free(raw);
    }

    const char *version = g.app_version ? g.app_version : "0";
    if (!stored[0]) {
        char fresh[256];
        snprintf(fresh, sizeof(fresh), "%s|%s", version, hash);
        zkg_kc_set(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_SELFHASH), fresh);
    } else {
        char storedVersion[96] = {0};
        const char *sep = strchr(stored, '|');
        if (sep) {
            size_t n = (size_t)(sep - stored);
            if (n >= sizeof(storedVersion)) n = sizeof(storedVersion) - 1;
            memcpy(storedVersion, stored, n);
            storedVersion[n] = '\0';
        }
        if (strcmp(storedVersion, version) == 0 && strcmp(sep ? sep + 1 : "", hash) != 0) {
            g.self_hash_ok = 0;
        }
        /* đổi version -> cập nhật mốc mới */
        if (strcmp(storedVersion, version) != 0) {
            char fresh[256];
            snprintf(fresh, sizeof(fresh), "%s|%s", version, hash);
            zkg_kc_set(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_SELFHASH), fresh);
        }
    }
    zkg_copy(g.self_hash, sizeof(g.self_hash), hash);
}

/* ---------------- payload ---------------- */

static char *zkg_build_payload(int with_integrity, long long *out_ts) {
    zkg_sb sb;
    zkg_sb_init(&sb, 1024);
    long long ts = (long long)time(0);

    char *model = zkg_device_model();
    char *osv = zkg_os_version();

    zkg_sb_append(&sb, "{");
    zkg_sb_append(&sb, "\"key\":");            zkg_sb_json_string(&sb, g.key ? g.key : "");
    zkg_sb_append(&sb, ",\"device_id\":");     zkg_sb_json_string(&sb, g.device_id ? g.device_id : (g.device_code[0] ? g.device_code : g.install_id));
    zkg_sb_append(&sb, ",\"device_code\":");   zkg_sb_json_string(&sb, g.device_code);
    zkg_sb_append(&sb, ",\"install_id\":");    zkg_sb_json_string(&sb, g.install_id);
    zkg_sb_append(&sb, ",\"hwid\":");          zkg_sb_json_string(&sb, g.install_id);
    zkg_sb_append(&sb, ",\"package_id\":");    zkg_sb_json_string(&sb, g.package_id ? g.package_id : "");
    zkg_sb_append(&sb, ",\"app_version\":");   zkg_sb_json_string(&sb, g.app_version ? g.app_version : "");
    zkg_sb_append(&sb, ",\"platform\":\"ios\"");
    zkg_sb_append(&sb, ",\"model\":");         zkg_sb_json_string(&sb, model ? model : "unknown");
    zkg_sb_append(&sb, ",\"os_version\":");    zkg_sb_json_string(&sb, osv ? osv : "unknown");
    zkg_sb_appendf(&sb, ",\"ts\":%lld", ts);

    if (g.boot_id[0]) {
        zkg_sb_append(&sb, ",\"boot_id\":");    zkg_sb_json_string(&sb, g.boot_id);
        zkg_sb_append(&sb, ",\"boot_proof\":"); zkg_sb_json_string(&sb, g.boot_proof);
    }

    if (with_integrity) {
        zkg_sb_append(&sb, ",\"integrity\":");
        zkg_build_integrity(&sb);
    }
    zkg_sb_append(&sb, "}");

    if (model) free(model);
    if (osv) free(osv);
    if (out_ts) *out_ts = ts;
    if (sb.error) { zkg_sb_free(&sb); return 0; }
    return sb.buf;
}

static char *zkg_nonce(void) {
    static unsigned counter = 0;
    char seed[96];
    char hex[65];
    counter++;
    snprintf(seed, sizeof(seed), "%ld|%d|%u", time(0), (int)(size_t)&g, counter);
    zkg_sha256_hex(seed, strlen(seed), hex);
    char *out = (char *)malloc(33);
    if (!out) return 0;
    memcpy(out, hex, 32);
    out[32] = '\0';
    return out;
}

static char *zkg_endpoint(const char *path_suffix) {
    if (!g.base_url || !path_suffix) return 0;
    zkg_sb sb;
    zkg_sb_init(&sb, 256);
    zkg_sb_append(&sb, g.base_url);
    zkg_sb_append(&sb, path_suffix);
    if (sb.error) { zkg_sb_free(&sb); return 0; }
    return sb.buf;
}

/* ---------------- boot handshake ---------------- */

/**
 * Lấy boot_id + challenge, ký HMAC để chứng minh chính thư viện này đang chạy.
 * Không có boot_proof -> server trả BOOT_REQUIRED (khi policy bật).
 */
static int zkg_boot(void) {
    g.boot_id[0] = '\0';
    g.boot_proof[0] = '\0';
    g.boot_attempted = 1;

    if (!g.base_url) return -1;

    zkg_sb sb;
    zkg_sb_init(&sb, 512);
    zkg_sb_append(&sb, "{\"package_id\":");
    zkg_sb_json_string(&sb, g.package_id ? g.package_id : "");
    zkg_sb_append(&sb, ",\"app_version\":");
    zkg_sb_json_string(&sb, g.app_version ? g.app_version : "");
    zkg_sb_append(&sb, ",\"install_id\":");
    zkg_sb_json_string(&sb, g.install_id);
    zkg_sb_append(&sb, ",\"device_code\":");
    zkg_sb_json_string(&sb, g.device_code);
    zkg_sb_append(&sb, "}");
    if (sb.error) { zkg_sb_free(&sb); return -1; }

    char *url = zkg_endpoint(zkg_s(ZS_BOOT));
    if (!url) { zkg_sb_free(&sb); return -1; }

    char *response = zkg_http_post(url, sb.buf, 0, 0, 0, 12);
    free(url);
    zkg_sb_free(&sb);
    if (!response) return -1;

    char *bootId = zkg_json_string(response, zkg_s(ZS_F_BOOT_ID));
    char *challenge = zkg_json_string(response, zkg_s(ZS_F_CHALLENGE));
    int ok = 0;

    if (bootId && bootId[0] && challenge && challenge[0]) {
        char msg[512];
        snprintf(msg, sizeof(msg), zkg_s(ZS_BOOT_MSG),
                 bootId, challenge, g.key ? g.key : "", g.install_id);
        char sig[65] = {0};
        if (g.client_secret && g.client_secret[0]) {
            zkg_hmac_sha256_hex(g.client_secret, msg, sig);
        }
        if (sig[0]) {
            zkg_copy(g.boot_id, sizeof(g.boot_id), bootId);
            zkg_copy(g.boot_proof, sizeof(g.boot_proof), sig);
            ok = 1;
        }
    }

    if (bootId) free(bootId);
    if (challenge) free(challenge);
    free(response);
    return ok ? 0 : -1;
}

/* ---------------- gọi server ---------------- */

static ZKGState zkg_parse_state(const char *action, const char *code) {
    if (!action) return ZKGStateLocked;
    if (strcmp(action, "allow") == 0) return ZKGStateAllowed;
    if (strcmp(action, "ban") == 0) return ZKGStateBanned;
    if (code && strcmp(code, zkg_s(ZS_TAMPERED)) == 0) return ZKGStateTampered;
    return ZKGStateLocked;
}

static int zkg_call(const char *suffix, int with_integrity, int keep_state_on_failure) {
    char *url = zkg_endpoint(suffix);
    if (!url) { zkg_set_state(ZKGStateError, zkg_s(ZS_NO_URL), "Chưa cấu hình base_url"); return -1; }

    /* v2: mọi attest đều kèm boot proof để chứng minh lib đang chạy */
    if (!g.boot_id[0] && g.key && g.key[0]) zkg_boot();

    long long ts = 0;
    char *payload = zkg_build_payload(with_integrity, &ts);
    if (!payload) { free(url); zkg_set_state(ZKGStateError, zkg_s(ZS_BUILD_FAILED), "Không tạo được payload"); return -1; }

    zkg_copy(g.last_payload, sizeof(g.last_payload), payload);

    char ts_buf[32];
    snprintf(ts_buf, sizeof(ts_buf), "%lld", ts);
    char *nonce = zkg_nonce();
    char sig[65] = {0};
    char signed_payload[8192];
    snprintf(signed_payload, sizeof(signed_payload), "%s\n%s\n%s",
             ts_buf, nonce ? nonce : "", payload);
    if (g.client_secret && g.client_secret[0]) {
        zkg_hmac_sha256_hex(g.client_secret, signed_payload, sig);
    }

    char *response = zkg_http_post(url, payload, ts_buf, nonce,
                                   sig[0] ? sig : 0, 15);
    free(url);
    free(payload);
    if (nonce) free(nonce);

    if (!response) {
        long long now = (long long)time(0);
        long long limit = g.lease_until + (g.grace > 0 ? g.grace : 0);
        if (keep_state_on_failure && now < limit) {
            g.state = ZKGStateAllowed;
            return 0;
        }
        if (keep_state_on_failure || g.ever_ok) {
            zkg_set_state(ZKGStateOffline, zkg_s(ZS_OFFLINE), "Không kết nối được máy chủ xác thực");
            return -1;
        }
        zkg_set_state(ZKGStateOffline, zkg_s(ZS_OFFLINE_FIRST), "Cần mạng cho lần xác thực đầu tiên");
        return -1;
    }

    int allowed = zkg_json_bool(response, zkg_s(ZS_F_ALLOWED));
    char *action = zkg_json_string(response, zkg_s(ZS_F_ACTION));
    char *code = zkg_json_string(response, zkg_s(ZS_F_CODE));
    char *message = zkg_json_string(response, "message");
    char *device_code = zkg_json_string(response, "device_code");
    char *lease_token = zkg_json_string(response, zkg_s(ZS_F_LEASE_TOKEN));
    double lease = zkg_json_number(response, "lease");
    double heartbeat = zkg_json_number(response, "policy.heartbeat_seconds");
    double grace = zkg_json_number(response, "policy.offline_grace_seconds");

    if (device_code && device_code[0] && strlen(device_code) < sizeof(g.device_code) &&
        strcmp(device_code, g.device_code) != 0) {
        zkg_copy(g.device_code, sizeof(g.device_code), device_code);
        zkg_kc_set(zkg_s(ZS_SERVICE), zkg_s(ZKG_KC_DEVCODE), g.device_code);
    }

    if (allowed) {
        g.ever_ok = 1;
        g.lease_until = (long long)time(0) + (long long)(lease > 30 ? lease : 90);
        if (heartbeat > 5 && heartbeat < 3600) g.heartbeat = (int)heartbeat;
        if (grace >= 0 && grace < 86400) g.grace = (int)grace;
        if (lease_token && lease_token[0]) {
            zkg_copy(g.lease_token, sizeof(g.lease_token), lease_token);
        }
        zkg_set_state(ZKGStateAllowed, zkg_s(ZS_OK), "");
        zkg_save_lease();
        free(action); free(code); free(message); free(device_code); free(lease_token);
        free(response);
        return 0;
    }

    ZKGState state = zkg_parse_state(action, code);
    g.lease_until = 0;
    g.lease_token[0] = '\0';
    zkg_set_state(state, code ? code : zkg_s(ZS_DENIED), message ? message : "Ứng dụng đã bị khóa");
    zkg_save_lease();
    free(action); free(code); free(message); free(device_code); free(lease_token);
    free(response);
    return -1;
}

/* ---------------- luồng nền ---------------- */

static void *zkg_thread_main(void *arg) {
    (void)arg;
    while (g.running) {
        int interval = g.heartbeat > 5 ? g.heartbeat : 30;
        for (int i = 0; i < interval && g.running; i++) usleep(1000000);
        if (!g.running) break;

        /* mỗi chu kỳ làm mới boot challenge (chống replay) */
        if (g.key && g.key[0]) zkg_boot();

        if (g.state == ZKGStateAllowed) {
            zkg_call(zkg_s(ZS_HEARTBEAT), 0, 1);
        } else {
            zkg_call(zkg_s(ZS_ATTEST), 1, 1);
        }

        long long now = (long long)time(0);
        if (g.state == ZKGStateAllowed && now > g.lease_until + (g.grace > 0 ? g.grace : 0)) {
            zkg_set_state(ZKGStateOffline, zkg_s(ZS_LEASE_EXPIRED), "Phiên xác thực đã hết hạn");
        }
    }
    return 0;
}

/* ---------------- API công khai ---------------- */

int ZKGInit(const ZKGConfig *cfg) {
    if (!cfg) return -1;
    memset(&g, 0, sizeof(g));
    g.initialized = 1;
    g.state = ZKGStateUnknown;
    g.base_url = zkg_dup(cfg->base_url);
    g.client_secret = zkg_dup(cfg->client_secret);
    g.key = zkg_norm_key(cfg->key);
    g.device_id = zkg_dup(cfg->device_id);
    g.package_id = zkg_dup(cfg->package_id);
    g.app_version = zkg_dup(cfg->app_version);
    g.module_name = zkg_dup(cfg->module_name);
    g.heartbeat = cfg->heartbeat_seconds > 5 ? cfg->heartbeat_seconds : 30;
    g.grace = cfg->offline_grace_seconds >= 0 ? cfg->offline_grace_seconds : 600;
    g.strict = cfg->strict;
    g.enforce_on_launch = cfg->enforce_on_launch;
    g.allow_offline_after_first = cfg->allow_offline_after_first;

    zkg_set_deny_attach();
    zkg_ensure_identity();
    zkg_selfcheck();
    zkg_load_lease();

    /* lib bị vá -> báo ngay, không đợi server */
    if (!g.self_hash_ok) {
        zkg_set_state(ZKGStateTampered, zkg_s(ZS_SELF_TAMPER),
                      "Thư viện bảo vệ đã bị chỉnh sửa");
        ZKGReport("self_tamper", "self_hash_changed");
    }
    return 0;
}

void ZKGSetKey(const char *key) {
    if (!g.initialized) return;
    char *next_key = zkg_norm_key(key);
    if (!next_key) return;
    if (g.key && strcmp(g.key, next_key) == 0) {
        free(next_key);
        return;
    }
    if (g.key) free(g.key);
    g.key = next_key;
    g.boot_id[0] = '\0';
    g.boot_proof[0] = '\0';
    g.boot_attempted = 0;
    g.lease_token[0] = '\0';
    g.lease_until = 0;
    g.ever_ok = 0;
    g.state = ZKGStateUnknown;
}

ZKGState ZKGBoot(void) {
    if (!g.initialized) return ZKGStateUnknown;
    if (zkg_boot() != 0) {
        zkg_set_state(ZKGStateError, zkg_s(ZS_BOOT_FAILED), "Không lấy được challenge");
    }
    return g.state;
}

ZKGState ZKGCheck(void) {
    if (!g.initialized) return ZKGStateUnknown;
    zkg_call(zkg_s(ZS_ATTEST), 1, 1);
    return g.state;
}

ZKGState ZKGHeartbeat(void) {
    if (!g.initialized) return ZKGStateUnknown;
    zkg_call(zkg_s(ZS_HEARTBEAT), 0, 1);
    return g.state;
}

ZKGState ZKGStart(void) {
    if (!g.initialized) return ZKGStateUnknown;
    if (!g.thread_started) {
        g.running = 1;
        if (pthread_create(&g.thread, 0, zkg_thread_main, 0) == 0) {
            pthread_detach(g.thread);
            g.thread_started = 1;
        } else {
            g.running = 0;
        }
    }
    return g.state;
}

ZKGState ZKGStateCurrent(void) { return g.state; }
const char *ZKGLastCode(void) { return g.code; }
const char *ZKGLastMessage(void) { return g.message; }
const char *ZKGDeviceCode(void) { return g.device_code; }
const char *ZKGInstallId(void) { return g.install_id; }

/* v2: vé để app gắn vào header X-ZKG-Lease của mọi API thật */
const char *ZKGLeaseToken(void) {
    if (g.state != ZKGStateAllowed) return "";
    long long now = (long long)time(0);
    if (g.lease_until > 0 && now > g.lease_until + (g.grace > 0 ? g.grace : 0)) return "";
    return g.lease_token;
}

int ZKGLeaseValid(void) {
    if (g.state != ZKGStateAllowed) return 0;
    if (!g.lease_token[0]) return 0;
    long long now = (long long)time(0);
    return !(g.lease_until > 0 && now > g.lease_until + (g.grace > 0 ? g.grace : 0));
}

int ZKGFeatureAllowed(const char *feature) {
    (void)feature;
    if (!g.initialized) return 0;
    if (!g.self_hash_ok) return 0;
    if (g.state == ZKGStateAllowed) {
        long long now = (long long)time(0);
        if (g.lease_until > 0 && now > g.lease_until + (g.grace > 0 ? g.grace : 0)) {
            zkg_set_state(ZKGStateOffline, zkg_s(ZS_LEASE_EXPIRED), "Phiên xác thực đã hết hạn");
            return 0;
        }
        return 1;
    }
    return 0;
}

void ZKGSetBlockHandler(ZKGBlockHandler handler) { g.handler = handler; }

void ZKGReport(const char *type, const char *detail) {
    if (!g.initialized) return;
    zkg_sb sb;
    zkg_sb_init(&sb, 256);
    zkg_sb_append(&sb, "{\"key\":");
    zkg_sb_json_string(&sb, g.key ? g.key : "");
    zkg_sb_append(&sb, ",\"device_code\":");
    zkg_sb_json_string(&sb, g.device_code);
    zkg_sb_append(&sb, ",\"type\":");
    zkg_sb_json_string(&sb, type ? type : "unknown");
    zkg_sb_append(&sb, ",\"detail\":");
    zkg_sb_json_string(&sb, detail ? detail : "");
    zkg_sb_append(&sb, ",\"severity\":\"warn\"}");
    if (sb.error) { zkg_sb_free(&sb); return; }

    char *url = zkg_endpoint(zkg_s(ZS_REPORT));
    if (url) {
        char *response = zkg_http_post(url, sb.buf, 0, 0, 0, 10);
        if (response) free(response);
        free(url);
    }
    zkg_sb_free(&sb);
}

int ZKGIntegritySnapshot(char *out, size_t out_len) {
    if (!out || out_len == 0) return -1;
    zkg_sb sb;
    zkg_sb_init(&sb, 512);

    char host_hash[65] = {0};
    char self_hash[65] = {0};
    if (zkg_text_hash(zkg_main_image_header(), host_hash) != 0) host_hash[0] = '\0';
    if (zkg_text_hash(zkg_self_image_header(), self_hash) != 0) self_hash[0] = '\0';

    zkg_sb_append(&sb, "{\"host_text_sha256\":");
    zkg_sb_json_string(&sb, host_hash);
    zkg_sb_append(&sb, ",\"self_text_sha256\":");
    zkg_sb_json_string(&sb, self_hash);
    zkg_sb_appendf(&sb, ",\"code_signature\":%s", zkg_has_code_signature(zkg_main_image_header()) ? "true" : "false");
    zkg_sb_appendf(&sb, ",\"cryptid\":%d", zkg_cryptid(zkg_main_image_header()));
    zkg_sb_appendf(&sb, ",\"jailbroken\":%s", zkg_is_jailbroken() ? "true" : "false");
    zkg_sb_appendf(&sb, ",\"self_hash_stable\":%s", g.self_hash_ok ? "true" : "false");
    zkg_sb_append(&sb, ",\"images\":");
    zkg_build_integrity(&sb);
    zkg_sb_append(&sb, "}");

    if (sb.error || !sb.buf) { zkg_sb_free(&sb); return -1; }
    size_t len = strlen(sb.buf);
    if (len + 1 > out_len) { zkg_sb_free(&sb); return -2; }
    memcpy(out, sb.buf, len + 1);
    zkg_sb_free(&sb);
    return 0;
}

void ZKGStop(void) {
    g.running = 0;
}
