// DarkSword - lop memory tren iOS
//
// 2 duong doc memory:
//   1) task_for_pid()  -> mach_vm_read_overwrite  (jailbreak, entitlement platform-application)
//   2) kernel read/write do ban dang ky (kfd / libkernrw / primitive cua ban)
//
// Neu task_for_pid fail (iOS 17+ hay chan), goi DSRegisterKernelRW() voi 2 con tro ham
// truoc khi attach - xem docs/calibration.md muc "kernel rw".
#pragma once
#import <Foundation/Foundation.h>
#include <mach/mach.h>
#include "ds_memory.h"

NS_ASSUME_NONNULL_BEGIN

namespace ds {
class MachMemory;
}

@interface DSMemoryIOS : NSObject
+ (nullable instancetype)attachToPid:(pid_t)pid;
- (BOOL)readAt:(uint64_t)addr into:(void *)buf length:(size_t)len;
- (BOOL)writeAt:(uint64_t)addr from:(const void *)buf length:(size_t)len;
@property(nonatomic, readonly) pid_t pid;
@property(nonatomic, readonly) BOOL attached;
- (void)enumerateRegions:(void (^)(uint64_t start, uint64_t end, BOOL executable))block;
@end

// dang ky kernel r/w (neu ban co primitive rieng)
typedef BOOL (*DSKernelReadFn)(uint64_t kaddr, void *out, size_t n);
typedef BOOL (*DSKernelWriteFn)(uint64_t kaddr, const void *in, size_t n);
void DSRegisterKernelRW(DSKernelReadFn rd, DSKernelWriteFn wr, uint64_t kernelSlide,
                        uint64_t userSlide);

// tim pid theo ten process (vd "COW" / ten binary game)
pid_t DSFindPidByName(NSString *name);
pid_t DSFindPidByBundleId(NSString *bundleId);

namespace ds {
class MachMemory : public Memory {
  public:
    explicit MachMemory(DSMemoryIOS *impl) : impl_(impl) {}
    bool read(uint64_t addr, void *out, size_t n) override;
    bool write(uint64_t addr, const void *in, size_t n) override;
    std::vector<Region> regions() override;

  private:
    __strong DSMemoryIOS *impl_;
};
}  // namespace ds

NS_ASSUME_NONNULL_END
