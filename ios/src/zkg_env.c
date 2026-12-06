/* zkg_env.c — v2: kiểm tra môi trường (jailbreak / debugger / chèn lib) */
#include "zkg_internal.h"
#include "zkg_strings.h"

#if defined(__APPLE__)
#  include <sys/types.h>
#  include <sys/sysctl.h>
#  include <sys/proc.h>
#  include <unistd.h>
#endif

#define ZKG_PT_DENY_ATTACH 31
extern int ptrace(int request, int pid, void *addr, int data);

/* Danh sách đường dẫn jailbreak — chuỗi đã được che trong binary */
static const int kJailbreakIds[] = {
    ZS_JB_CYDIA,
    ZS_JB_SUBSTRATE,
    ZS_JB_SSHD,
    ZS_JB_APT,
    ZS_JB_JB_ROOT,
    ZS_JB_HOOKER
};

int zkg_is_jailbroken(void) {
    char path[256];
    for (size_t i = 0; i < sizeof(kJailbreakIds) / sizeof(kJailbreakIds[0]); i++) {
        zkg_sd(kJailbreakIds[i], path, sizeof(path));
        if (path[0] && access(path, F_OK) == 0) return 1;
    }
    return 0;
}

/* Chặn debugger gắn vào tiến trình. Gọi một lần lúc khởi tạo. */
void zkg_set_deny_attach(void) {
    ptrace(ZKG_PT_DENY_ATTACH, 0, 0, 0);
}

int zkg_is_debugged(void) {
#if defined(__APPLE__)
    /* Hỏi kernel: tiến trình có đang bị P_TRACED không (lldb/frida/…).
       Không kill tiến trình để tránh oan trên TestFlight. */
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid() };
    struct kinfo_proc info;
    memset(&info, 0, sizeof(info));
    size_t size = sizeof(info);
    if (sysctl(mib, 4, &info, &size, 0, 0) != 0) return 0;
    return (info.kp_proc.p_flag & P_TRACED) ? 1 : 0;
#else
    return 0;
#endif
}

int zkg_env_injection(void) {
    const int ids[] = { ZS_DYLD_INSERT, ZS_DYLD_FW, ZS_DYLD_LIB, ZS_DYLD_FALLBACK };
    char name[96];
    for (size_t i = 0; i < sizeof(ids) / sizeof(ids[0]); i++) {
        zkg_sd(ids[i], name, sizeof(name));
        char *value = getenv(name);
        if (value && value[0]) return 1;
    }
    return 0;
}
