//
//  KernelBoot.m — Fl0rk-style kernel boot
//
//  Main app: kexploit + KeepAlive + hidden ESP host (timer only).
//  Drawing: SpringBoard dedicated UIWindow via RemoteCall (all-apps).
//  No DirectOverlay / SBSAccessibility path.
//

#import "KernelBoot.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <unistd.h>
#import "../kexploit/kexploit_opa334.h"
#import "../kexploit/kutils.h"
#import "../sandbox_escape.h"
#import "../esp/DSMemory.h"
#import "../remote/SpringBoardOverlay.h"
#import "../remote/RemoteCall.h"
#import "KeepAlive.h"
#import "../esp/hud/DirectOverlay.h"

kernel_boot_log_fn kernelBootLog = NULL;

static volatile int g_booting = NO;
static volatile int g_ready = NO;
static volatile int g_hubActive = NO;
static volatile int g_hubGeneration = 0;
static volatile int g_restartAfterBoot = NO;
static dispatch_queue_t g_bootQueue;

static BOOL boot_generation_is_active(int generation) {
    return __sync_fetch_and_add(&g_hubGeneration, 0) == generation &&
           __sync_fetch_and_add(&g_hubActive, 0) != 0;
}

static void boot_finish(int generation, BOOL failed) {
    if (failed && __sync_fetch_and_add(&g_hubGeneration, 0) == generation) {
        __sync_lock_test_and_set(&g_hubActive, 0);
    }
    __sync_lock_test_and_set(&g_booting, 0);
    if (__sync_lock_test_and_set(&g_restartAfterBoot, 0)) {
        kernelBootStart();
    }
}

static void L(NSString *fmt, ...) NS_FORMAT_FUNCTION(1,2);
static void L(NSString *fmt, ...) {
    if (!kernelBootLog) return;
    va_list ap;
    va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    dispatch_async(dispatch_get_main_queue(), ^{ kernelBootLog(s); });
}

static void boot_start_keepalive(int generation) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!boot_generation_is_active(generation)) return;
        [[KeepAlive shared] start];
    });
}

static void boot_start_esp_host(int generation) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!boot_generation_is_active(generation)) return;
        extern int StartESPHost(void);
        StartESPHost();
        if (!boot_generation_is_active(generation)) {
            StopESPHost();
            return;
        }
        NSLog(@"[BOOT] ESP host (hidden) — paint via SpringBoard only");
    });
}

static void boot_start_sb_overlay(int generation) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        static const int delays[] = {3, 2, 3, 4}; // cumulative: 3s, 5s, 8s, 12s
        for (int attempt = 0; attempt < 4; attempt++) {
            if (!boot_generation_is_active(generation)) return;
            sleep(delays[attempt]);
            if (!boot_generation_is_active(generation)) return;
            int sbret = SBoardStartOverlay();
            if (!boot_generation_is_active(generation)) {
                SBoardStopOverlay();
                return;
            }
            if (sbret == 0) {
                NSLog(@"[BOOT] SpringBoard overlay OK attempt %d", attempt + 1);
                L(@"OK SpringBoard overlay live (attempt %d).", attempt + 1);
                return;
            }
            RemoteCallInitFailure fail = remote_call_last_init_failure();
            const char *why = remote_call_init_failure_description(fail);
            NSString *whyStr = why ? [NSString stringWithUTF8String:why] : @"?";
            NSLog(@"[BOOT] SpringBoard overlay attempt %d failed rc=%d fail=%@ code=%d",
                  attempt + 1, sbret, whyStr, (int)fail);
            // L() is NSString formatting — must use %@ for NSString*, never %s.
            L(@"WARN SB overlay attempt %d rc=%d (%@)",
              attempt + 1, sbret, whyStr);
        }
        L(@"ERR SpringBoard overlay failed after 4 attempts — ESP will not draw over FF.");
    });
}

void kernelBootStart(void) {
    if (__sync_fetch_and_add(&g_booting, 0)) {
        if (!__sync_fetch_and_add(&g_hubActive, 0)) {
            __sync_lock_test_and_set(&g_restartAfterBoot, 1);
        }
        return;
    }

    int generation = __sync_add_and_fetch(&g_hubGeneration, 1);
    __sync_lock_test_and_set(&g_hubActive, 1);
    if (g_ready) {
        L(@"OK Already booted — re-establishing SpringBoard overlay + ESP host.");
        boot_start_keepalive(generation);
        boot_start_sb_overlay(generation);
        boot_start_esp_host(generation);
        return;
    }

    __sync_lock_test_and_set(&g_booting, 1);
    if (!g_bootQueue) {
        g_bootQueue = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
    }

    dispatch_async(g_bootQueue, ^{
        if (!boot_generation_is_active(generation)) {
            boot_finish(generation, NO);
            return;
        }
        L(@"RUN 1/6 Authorizing protected ESP access");
        L(@"OK Device authorized — no key required.");

        L(@"RUN 2/6 Cleaning previous runtime state");
        ds_detach();
        L(@"DONE Cleanup complete.");
        if (!boot_generation_is_active(generation)) {
            boot_finish(generation, NO);
            return;
        }

        L(@"RUN 3/6 Racing kernel allocator for r/w primitives.");
        L(@"KRW Racing TCP socket zone allocator...");
        int kret = kexploit_opa334();
        extern uint64_t g_dbg_rwSocketPcb;
        extern uint64_t g_dbg_socket;
        extern uint64_t g_dbg_thread;
        L(@"[verify] rwSocketPcb=0x%llx", g_dbg_rwSocketPcb);
        L(@"[verify] socket=0x%llx", g_dbg_socket);
        L(@"[verify] thread=0x%llx", g_dbg_thread);
        if (kret != 0) {
            L(@"ERR Kernel exploit failed (%d)", kret);
            L(@"DONE Boot aborted at stage 3/6.");
            boot_finish(generation, YES);
            return;
        }
        L(@"OK Kernel memory r/w acquired.");

        uint64_t self_proc = proc_self();
        int sret = sandbox_escape(self_proc);
        __sync_lock_test_and_set(&g_ready, 1);
        L(sret == 0 ? @"OK Sandbox escaped (R+W filesystem)."
                    : @"WARN sandbox_escape returned %d", sret);
        if (!boot_generation_is_active(generation)) {
            boot_finish(generation, NO);
            return;
        }

        L(@"RUN 4/6 Initializing Background KeepAlive");
        boot_start_keepalive(generation);
        L(@"OK KeepAlive started.");

        L(@"RUN 5/6 Opening SpringBoard dedicated overlay (staged)");
        boot_start_sb_overlay(generation);
        L(@"OK SpringBoard session pending (background).");

        L(@"RUN 6/6 Starting hidden ESP host (mirror → SpringBoard)");
        boot_start_esp_host(generation);
        L(@"OK ESP host started — draw only via SpringBoard.");
        boot_finish(generation, NO);
    });
}

void kernelBootStop(void) {
    __sync_lock_test_and_set(&g_hubActive, 0);
    __sync_add_and_fetch(&g_hubGeneration, 1);
    __sync_lock_test_and_set(&g_restartAfterBoot, 0);

    SBoardStopOverlay();
    dispatch_async(dispatch_get_main_queue(), ^{
        StopESPHost();
        [[KeepAlive shared] stop];
        // Stop game-memory reads too. The kernel exploit primitive itself is
        // intentionally left resident; restoring its corrupted socket can
        // panic the device, so a reboot is required to fully clear it.
        ds_detach();
    });
    L(@"Hub stopped.");
}

BOOL kernelBootReady(void) { return __sync_fetch_and_add(&g_ready, 0) != 0; }
BOOL kernelBootHubActive(void) { return __sync_fetch_and_add(&g_hubActive, 0) != 0; }
