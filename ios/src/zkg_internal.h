/* zkg_internal.h — khai báo nội bộ, không phụ thuộc SDK (build được bằng clang/zcc) */
#ifndef ZKG_INTERNAL_H
#define ZKG_INTERNAL_H

#include <stdint.h>
#include <stddef.h>
#include "../include/ZKGuard.h"

/* ---------- libc ---------- */
extern void  *malloc(size_t);
extern void  *calloc(size_t, size_t);
extern void   free(void *);
extern void  *memset(void *, int, size_t);
extern void  *memcpy(void *, const void *, size_t);
extern int    memcmp(const void *, const void *, size_t);
extern size_t strlen(const char *);
extern int    strcmp(const char *, const char *);
extern int    strncmp(const char *, const char *, size_t);
extern char  *strstr(const char *, const char *);
extern char  *strchr(const char *, int);
extern char  *strncpy(char *, const char *, size_t);
extern char  *strdup(const char *);
extern int    sscanf(const char *, const char *, ...);
extern int    snprintf(char *, size_t, const char *, ...);
extern int    access(const char *, int);
extern char  *getenv(const char *);
extern long   time(long *);
extern int    usleep(unsigned int);

#ifndef R_OK
#define R_OK 4
#endif
#ifndef F_OK
#define F_OK 0
#endif

/* ---------- pthread ---------- */
typedef unsigned long zkg_pthread_t;
extern int pthread_create(zkg_pthread_t *, const void *, void *(*)(void *), void *);
extern int pthread_detach(zkg_pthread_t);

/* ---------- dyld ---------- */
extern uint32_t     _dyld_image_count(void);
extern const char  *_dyld_get_image_name(uint32_t);
extern const void  *_dyld_get_image_header(uint32_t);

/* ---------- mach-o ---------- */
#define ZKG_MH_MAGIC_64 0xfeedfacfu
#define ZKG_LC_SEGMENT_64       0x19u
#define ZKG_LC_LOAD_DYLIB       0x0cu
#define ZKG_LC_ID_DYLIB         0x0du
#define ZKG_LC_LOAD_WEAK_DYLIB  0x80000018u
#define ZKG_LC_REEXPORT_DYLIB   0x8000001fu
#define ZKG_LC_LOAD_UPWARD_DYLIB 0x80000023u
#define ZKG_LC_CODE_SIGNATURE   0x1du
#define ZKG_LC_ENCRYPTION_INFO_64 0x2cu

typedef struct {
    uint32_t magic;
    uint32_t cputype;
    uint32_t cpusubtype;
    uint32_t filetype;
    uint32_t ncmds;
    uint32_t sizeofcmds;
    uint32_t flags;
    uint32_t reserved;
} zkg_mach_header_64;

typedef struct {
    uint32_t cmd;
    uint32_t cmdsize;
    char     segname[16];
    uint64_t vmaddr;
    uint64_t vmsize;
    uint64_t fileoff;
    uint64_t filesize;
    int32_t  maxprot;
    int32_t  initprot;
    uint32_t nsects;
    uint32_t flags;
} zkg_segment_command_64;

typedef struct {
    uint32_t cmd;
    uint32_t cmdsize;
    uint32_t name_offset;
    uint32_t timestamp;
    uint32_t current_version;
    uint32_t compatibility_version;
} zkg_dylib_command;

typedef struct {
    uint32_t cmd;
    uint32_t cmdsize;
    uint32_t dataoff;
    uint32_t datasize;
} zkg_linkedit_data_command;

typedef struct {
    uint32_t cmd;
    uint32_t cmdsize;
    uint32_t cryptoff;
    uint32_t cryptsize;
    uint32_t cryptid;
    uint32_t pad;
} zkg_encryption_info_64_command;

/* ---------- bridge (Objective-C) ---------- */
char   *zkg_http_post(const char *url, const char *body,
                      const char *ts, const char *nonce, const char *sig,
                      int timeout_seconds);
char   *zkg_kc_get(const char *service, const char *account);
int     zkg_kc_set(const char *service, const char *account, const char *value);
int     zkg_kc_delete(const char *service, const char *account);
char   *zkg_device_model(void);
char   *zkg_os_version(void);
char   *zkg_idfv(void);
char   *zkg_json_string(const char *json, const char *path);
double  zkg_json_number(const char *json, const char *path);
int     zkg_json_bool(const char *json, const char *path);
void    zkg_main_thread_call(void (*fn)(void *), void *ctx);
void    zkg_set_deny_attach(void);

/* ---------- sha256 / hmac ---------- */
void zkg_sha256(const void *data, size_t len, uint8_t out[32]);
void zkg_sha256_hex(const void *data, size_t len, char out_hex[65]);
void zkg_hmac_sha256_hex(const char *key, const char *msg, char out_hex[65]);

/* ---------- json builder ---------- */
typedef struct {
    char  *buf;
    size_t len;
    size_t cap;
    int    error;
} zkg_sb;

void zkg_sb_init(zkg_sb *sb, size_t initial);
void zkg_sb_free(zkg_sb *sb);
void zkg_sb_append(zkg_sb *sb, const char *s);
void zkg_sb_appendf(zkg_sb *sb, const char *fmt, ...);
void zkg_sb_json_string(zkg_sb *sb, const char *s);

/* ---------- mach-o helpers ---------- */
const void *zkg_main_image_header(void);
const void *zkg_self_image_header(void);
int  zkg_text_hash(const void *header, char out_hex[65]);
int  zkg_has_code_signature(const void *header);
int  zkg_cryptid(const void *header);

/* ---------- runtime env ---------- */
int  zkg_is_jailbroken(void);
int  zkg_is_debugged(void);
int  zkg_env_injection(void);

#endif /* ZKG_INTERNAL_H */
