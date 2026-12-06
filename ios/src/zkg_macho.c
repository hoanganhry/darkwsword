/* zkg_macho.c — đọc Mach-O: hash __TEXT, chữ ký số, trạng thái mã hóa */
#include "zkg_internal.h"

typedef struct {
    const char *dli_fname;
    void       *dli_fbase;
    const char *dli_sname;
    void       *dli_saddr;
} zkg_dl_info;

extern int dladdr(const void *addr, zkg_dl_info *info);

const void *zkg_main_image_header(void) {
    return _dyld_get_image_header(0);
}

/* Image chứa chính lib này (khi nhúng vào dylib hay app đều đúng). */
const void *zkg_self_image_header(void) {
    zkg_dl_info info;
    memset(&info, 0, sizeof(info));
    if (dladdr((const void *)&zkg_self_image_header, &info) && info.dli_fbase) {
        return info.dli_fbase;
    }
    return 0;
}

static const zkg_segment_command_64 *zkg_find_segment(const void *header, const char *name) {
    if (!header) return 0;
    const zkg_mach_header_64 *mh = (const zkg_mach_header_64 *)header;
    if (mh->magic != ZKG_MH_MAGIC_64) return 0;
    const uint8_t *p = (const uint8_t *)header + sizeof(zkg_mach_header_64);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const zkg_segment_command_64 *seg = (const zkg_segment_command_64 *)p;
        if (seg->cmd == ZKG_LC_SEGMENT_64) {
            if (strncmp(seg->segname, name, 16) == 0) return seg;
        }
        if (seg->cmdsize < 8) break;
        p += seg->cmdsize;
    }
    return 0;
}

int zkg_text_hash(const void *header, char out_hex[65]) {
    if (!out_hex) return -1;
    out_hex[0] = '\0';
    const zkg_segment_command_64 *text = zkg_find_segment(header, "__TEXT");
    if (!text || text->filesize == 0) return -1;
    const uint8_t *base = (const uint8_t *)header + text->fileoff;
    zkg_sha256_hex(base, (size_t)text->filesize, out_hex);
    return 0;
}

int zkg_has_code_signature(const void *header) {
    if (!header) return 0;
    const zkg_mach_header_64 *mh = (const zkg_mach_header_64 *)header;
    if (mh->magic != ZKG_MH_MAGIC_64) return 0;
    const uint8_t *p = (const uint8_t *)header + sizeof(zkg_mach_header_64);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const zkg_linkedit_data_command *cmd = (const zkg_linkedit_data_command *)p;
        if (cmd->cmd == ZKG_LC_CODE_SIGNATURE && cmd->datasize > 0) return 1;
        if (cmd->cmdsize < 8) break;
        p += cmd->cmdsize;
    }
    return 0;
}

int zkg_cryptid(const void *header) {
    if (!header) return -1;
    const zkg_mach_header_64 *mh = (const zkg_mach_header_64 *)header;
    if (mh->magic != ZKG_MH_MAGIC_64) return -1;
    const uint8_t *p = (const uint8_t *)header + sizeof(zkg_mach_header_64);
    for (uint32_t i = 0; i < mh->ncmds; i++) {
        const zkg_encryption_info_64_command *enc = (const zkg_encryption_info_64_command *)p;
        if (enc->cmd == ZKG_LC_ENCRYPTION_INFO_64) return (int)enc->cryptid;
        if (enc->cmdsize < 8) break;
        p += enc->cmdsize;
    }
    return 0;
}
