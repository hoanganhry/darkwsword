#import "DSMemoryIOS.h"
#include <strings.h>
#include <string.h>

#include <limits.h>
#include <mach-o/loader.h>
#include <sys/sysctl.h>
#include <mach-o/dyld_images.h>

static DSKernelReadFn g_kread = nullptr;
static DSKernelWriteFn g_kwrite = nullptr;
static uint64_t g_kslide = 0;
static uint64_t g_uslide = 0;

void DSRegisterKernelRW(DSKernelReadFn rd, DSKernelWriteFn wr, uint64_t kernelSlide,
                        uint64_t userSlide) {
    g_kread = rd;
    g_kwrite = wr;
    g_kslide = kernelSlide;
    g_uslide = userSlide;
}

static BOOL DSGetProcessPath(pid_t pid, char *path, size_t capacity) {
    int mib[3] = {CTL_KERN, KERN_PROCARGS2, pid};
    size_t size = 0;
    if (sysctl(mib, 3, nullptr, &size, nullptr, 0) != 0 || size <= sizeof(int)) return NO;

    char *args = (char *)malloc(size);
    if (!args) return NO;
    BOOL found = NO;
    if (sysctl(mib, 3, args, &size, nullptr, 0) == 0 && size > sizeof(int)) {
        const char *execPath = args + sizeof(int);
        size_t remaining = size - sizeof(int);
        while (remaining && *execPath == '\0') {
            ++execPath;
            --remaining;
        }
        size_t length = strnlen(execPath, remaining);
        if (length > 0 && length < capacity && length < remaining) {
            memcpy(path, execPath, length);
            path[length] = '\0';
            found = YES;
        }
    }
    free(args);
    return found;
}

// ------------------------------------------------------------------ proc
pid_t DSFindPidByName(NSString *name) {
    if (!name.length) return -1;
    int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0};
    size_t size = 0;
    if (sysctl(mib, 4, nullptr, &size, nullptr, 0) != 0) return -1;
    struct kinfo_proc *procs = (struct kinfo_proc *)malloc(size);
    if (!procs) return -1;
    if (sysctl(mib, 4, procs, &size, nullptr, 0) != 0) {
        free(procs);
        return -1;
    }
    pid_t found = -1;
    size_t count = size / sizeof(struct kinfo_proc);
    for (size_t i = 0; i < count; ++i) {
        const char *p = procs[i].kp_proc.p_comm;
        if (p && strcasecmp(p, name.UTF8String) == 0) {
            found = procs[i].kp_proc.p_pid;
            break;
        }
    }
    free(procs);
    return found;
}

pid_t DSFindPidByBundleId(NSString *bundleId) {
    if (!bundleId.length) return -1;
    int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0};
    size_t size = 0;
    if (sysctl(mib, 4, nullptr, &size, nullptr, 0) != 0) return -1;
    struct kinfo_proc *procs = (struct kinfo_proc *)malloc(size);
    if (!procs) return -1;
    if (sysctl(mib, 4, procs, &size, nullptr, 0) != 0) {
        free(procs);
        return -1;
    }
    pid_t found = -1;
    size_t count = size / sizeof(struct kinfo_proc);
    for (size_t i = 0; i < count; ++i) {
        pid_t pid = procs[i].kp_proc.p_pid;
        char path[PATH_MAX] = {0};
        if (!DSGetProcessPath(pid, path, sizeof(path))) continue;
        NSString *p = [NSString stringWithUTF8String:path];
        NSRange appRange = [p rangeOfString:@".app/"];
        if (appRange.location != NSNotFound) {
            NSString *appPath = [[p substringToIndex:appRange.location] stringByAppendingString:@".app"];
            NSString *infoPath = [appPath stringByAppendingPathComponent:@"Info.plist"];
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:infoPath];
            if ([info[@"CFBundleIdentifier"] isEqualToString:bundleId]) {
                found = pid;
                break;
            }
        }
    }
    free(procs);
    return found;
}

// ------------------------------------------------------------------ impl
@implementation DSMemoryIOS {
    mach_port_t _task;
}

@synthesize pid = _pid;
@synthesize attached = _attached;

+ (instancetype)attachToPid:(pid_t)pid {
    DSMemoryIOS *m = [DSMemoryIOS new];
    m->_pid = pid;
    m->_task = MACH_PORT_NULL;
    m->_attached = NO;
    if (pid > 0) {
        kern_return_t kr = task_for_pid(mach_task_self(), pid, &m->_task);
        if (kr == KERN_SUCCESS && m->_task != MACH_PORT_NULL) {
            m->_attached = YES;
        }
    }
    return m;
}

- (void)dealloc {
    if (_task != MACH_PORT_NULL && _task != mach_task_self()) {
        mach_port_deallocate(mach_task_self(), _task);
    }
}

- (BOOL)readAt:(uint64_t)addr into:(void *)buf length:(size_t)len {
    if (!addr || !buf || !len) return NO;
    if (_attached && _task != MACH_PORT_NULL) {
        vm_size_t outSize = 0;
        kern_return_t kr = vm_read_overwrite(_task, (vm_address_t)addr,
                                             (vm_size_t)len,
                                             (vm_address_t)buf, &outSize);
        if (kr == KERN_SUCCESS && outSize == len) return YES;
    }
    if (g_kread) {
        return g_kread(addr + g_uslide, buf, len) ? YES : NO;
    }
    return NO;
}

- (BOOL)writeAt:(uint64_t)addr from:(const void *)buf length:(size_t)len {
    if (!addr || !buf || !len) return NO;
    if (_attached && _task != MACH_PORT_NULL) {
        kern_return_t kr = vm_write(_task, (vm_address_t)addr,
                                    (vm_offset_t)buf, (mach_msg_type_number_t)len);
        if (kr == KERN_SUCCESS) return YES;
    }
    if (g_kwrite) return g_kwrite(addr + g_uslide, buf, len) ? YES : NO;
    return NO;
}

- (void)enumerateRegions:(void (^)(uint64_t, uint64_t, BOOL))block {
    if (!_attached || _task == MACH_PORT_NULL || !block) return;
    vm_address_t addr = 0;
    while (YES) {
        vm_size_t size = 0;
        natural_t depth = 1;
        vm_region_submap_info_data_64_t info{};
        mach_msg_type_number_t count = VM_REGION_SUBMAP_INFO_COUNT_64;
        kern_return_t kr = vm_region_recurse(_task, &addr, &size, &depth,
                                             (vm_region_recurse_info_t)&info, &count);
        if (kr != KERN_SUCCESS || size == 0) break;
        if (info.is_submap) {
            addr += size ? size : 0x1000;
            continue;
        }
        BOOL exec = (info.protection & VM_PROT_EXECUTE) != 0;
        BOOL readable = (info.protection & VM_PROT_READ) != 0;
        if (readable) block((uint64_t)addr, (uint64_t)(addr + size), exec);
        addr += size;
    }
}

- (NSString *)moduleNameAt:(uint64_t)addr {
    // doc Mach-O header de lay LC_ID_DYLIB (dung cho debug)
    struct mach_header_64 h{};
    if (![self readAt:addr into:&h length:sizeof(h)]) return nil;
    if (h.magic != MH_MAGIC_64) return nil;
    return @"mach-o";
}

@end

// ------------------------------------------------------------------ ds bridge
namespace ds {

bool MachMemory::read(uint64_t addr, void *out, size_t n) {
    return [impl_ readAt:addr into:out length:n];
}

bool MachMemory::write(uint64_t addr, const void *in, size_t n) {
    return [impl_ writeAt:addr from:in length:n];
}

std::vector<Region> MachMemory::regions() {
    std::vector<Region> out;
    mach_vm_address_t addr = 0;
    mach_vm_size_t size = 0;
    natural_t depth = 0;
    vm_region_submap_info_data_64_t info{};
    mach_msg_type_number_t count = VM_REGION_SUBMAP_INFO_COUNT_64;
    (void)addr; (void)size; (void)depth; (void)info; (void)count;
    if (!impl_) return out;
    std::vector<Region> *outPtr = &out;
    [impl_ enumerateRegions:^(uint64_t s, uint64_t e, BOOL exec) {
        outPtr->push_back({s, e, true, false, exec ? true : false});
    }];
    return out;
}

}  // namespace ds
