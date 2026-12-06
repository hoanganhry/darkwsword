/* zkg_json.c — bộ dựng chuỗi JSON nhỏ gọn (không cấp phát thư viện ngoài) */
#include "zkg_internal.h"
#include <stdarg.h>

extern int vsnprintf(char *, size_t, const char *, va_list);

void zkg_sb_init(zkg_sb *sb, size_t initial) {
    sb->cap = initial < 128 ? 128 : initial;
    sb->buf = (char *)malloc(sb->cap);
    sb->len = 0;
    sb->error = 0;
    if (!sb->buf) { sb->error = 1; sb->cap = 0; return; }
    sb->buf[0] = '\0';
}

void zkg_sb_free(zkg_sb *sb) {
    if (sb->buf) free(sb->buf);
    sb->buf = 0;
    sb->len = 0;
    sb->cap = 0;
}

static void zkg_sb_reserve(zkg_sb *sb, size_t extra) {
    if (sb->error) return;
    if (sb->len + extra + 1 <= sb->cap) return;
    size_t cap = sb->cap ? sb->cap : 128;
    while (cap < sb->len + extra + 1) cap *= 2;
    char *next = (char *)malloc(cap);
    if (!next) { sb->error = 1; return; }
    if (sb->buf) {
        memcpy(next, sb->buf, sb->len + 1);
        free(sb->buf);
    }
    sb->buf = next;
    sb->cap = cap;
}

void zkg_sb_append(zkg_sb *sb, const char *s) {
    if (!s || sb->error) return;
    size_t len = strlen(s);
    zkg_sb_reserve(sb, len);
    if (sb->error) return;
    memcpy(sb->buf + sb->len, s, len + 1);
    sb->len += len;
}

void zkg_sb_appendf(zkg_sb *sb, const char *fmt, ...) {
    if (sb->error) return;
    char stack[512];
    va_list ap;
    va_start(ap, fmt);
    int needed = vsnprintf(stack, sizeof(stack), fmt, ap);
    va_end(ap);
    if (needed < 0) { sb->error = 1; return; }
    if ((size_t)needed < sizeof(stack)) {
        zkg_sb_append(sb, stack);
        return;
    }
    char *heap = (char *)malloc((size_t)needed + 1);
    if (!heap) { sb->error = 1; return; }
    va_start(ap, fmt);
    vsnprintf(heap, (size_t)needed + 1, fmt, ap);
    va_end(ap);
    zkg_sb_append(sb, heap);
    free(heap);
}

void zkg_sb_json_string(zkg_sb *sb, const char *s) {
    if (sb->error) return;
    zkg_sb_append(sb, "\"");
    if (s) {
        for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
            unsigned char c = *p;
            switch (c) {
                case '"':  zkg_sb_append(sb, "\\\""); break;
                case '\\': zkg_sb_append(sb, "\\\\"); break;
                case '\n': zkg_sb_append(sb, "\\n");  break;
                case '\r': zkg_sb_append(sb, "\\r");  break;
                case '\t': zkg_sb_append(sb, "\\t");  break;
                default:
                    if (c < 0x20) {
                        zkg_sb_appendf(sb, "\\u%04x", c);
                    } else {
                        char one[2] = { (char)c, 0 };
                        zkg_sb_append(sb, one);
                    }
            }
        }
    }
    zkg_sb_append(sb, "\"");
}
