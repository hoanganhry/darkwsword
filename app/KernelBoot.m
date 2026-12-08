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
#import <sys/sysctl.h>
#import <sys/time.h>
#import "../kexploit/kexploit_opa334.h"
#import "../kexploit/kutils.h"
#import "../sandbox_escape.h"
#import "../esp/DSMemory.h"
#import "../remote/SpringBoardOverlay.h"
#import "../remote/RemoteCall.h"
#import "KeepAlive.h"
#import "../esp/hud/DirectOverlay.h"

kernel_boot_log_fn kernelBootLog = NULL;

static void L(NSString *fmt, ...) NS_FORMAT_FUNCTION(1,2);
static volatile BOOL g_booting = NO;
static volatile BOOL g_ready = NO;
static volatile BOOL g_stopRequested = NO;
static dispatch_queue_t g_bootQueue;

// The kernel exploit intentionally leaves corrupted sockets allocated. Only
// permit one attempt per device boot so a relaunch cannot leak another pair.
static BOOL claimKernelExploitAttemptForCurrentBoot(void) {
    struct timeval bootTime = {0};
    size_t size = sizeof(bootTime);
    if (sysctlbyname("kern.boottime", &bootTime, &size, NULL, 0) != 0 || bootTime.tv_sec <= 0) {
        L(@"ERR Could not identify boot session; refusing another kernel exploit attempt.");
        return NO;
    }

    NSString *bootID = [NSString stringWithFormat:@"%lld", (long long)bootTime.tv_sec];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *lastBootID = [defaults stringForKey:@"KernelExploitAttemptBootID"];
    if ([lastBootID isEqualToString:bootID]) {
        L(@"ERR Kernel exploit already attempted this boot. Restart the device before retrying.");
        return NO;
    }

    NSDate *now = [NSDate date];
    NSDate *lastAttempt = [defaults objectForKey:@"KernelExploitLastAttemptAt"];
    if ([lastAttempt isKindOfClass:[NSDate class]] && [now timeIntervalSinceDate:lastAttempt] < 900.0) {
        L(@"ERR A kernel exploit attempt was recent. Wait 15 minutes before trying again.");
        return NO;
    }

    [defaults setObject:bootID forKey:@"KernelExploitAttemptBootID"];
    [defaults setObject:now forKey:@"KernelExploitLastAttemptAt"];
    if (![defaults synchronize]) {
        L(@"ERR Could not save exploit guard; refusing to run the kernel exploit.");
        return NO;
    }
    return YES;
}

static void L(NSString *fmt, ...) {
    if (!kernelBootLog) return;
    va_list ap;
    va_start(ap, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:ap];
    va_end(ap);
    dispatch_async(dispatch_get_main_queue(), ^{ kernelBootLog(s); });
}

static void boot_start_esp_host(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (g_stopRequested) return;
        StartESPHost();
        NSLog(@"[BOOT] ESP host (hidden) — paint via SpringBoard only");
    });
}

static void boot_start_sb_overlay(void) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        static const int delays[] = {3, 2, 3, 4}; // cumulative: 3s, 5s, 8s, 12s
        for (int attempt = 0; attempt < 4; attempt++) {
            if (g_stopRequested) return;
            sleep(delays[attempt]);
            if (g_stopRequested) return;
            int sbret = SBoardStartOverlay();
            if (g_stopRequested) {
                if (sbret == 0) SBoardStopOverlay();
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
    if (g_booting) return;
    if (g_ready) {
        L(@"OK Hub is already running.");
        return;
    }

    g_stopRequested = NO;
    g_booting = YES;
    if (!g_kexploit_ready && !claimKernelExploitAttemptForCurrentBoot()) {
        g_booting = NO;
        return;
    }

    if (!g_bootQueue) {
        g_bootQueue = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
    }

    if (g_kexploit_ready) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), g_bootQueue, ^{
            if (g_stopRequested) {
                g_booting = NO;
                return;
            }
            [[KeepAlive shared] start];
            boot_start_sb_overlay();
            boot_start_esp_host();
            if (g_stopRequested) {
                SBoardStopOverlay();
                StopESPHost();
                [[KeepAlive shared] stop];
                g_booting = NO;
                return;
            }
            g_ready = YES;
            g_booting = NO;
        });
        return;
    }

    dispatch_async(g_bootQueue, ^{
        L(@"RUN 1/6 Authorizing protected ESP access");
        L(@"OK Device authorized — no key required.");

        L(@"RUN 2/6 Cleaning previous runtime state");
        ds_detach();
        L(@"DONE Cleanup complete.");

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
            g_booting = NO;
            return;
        }
        L(@"OK Kernel memory r/w acquired.");

        if (g_stopRequested) {
            g_booting = NO;
            return;
        }

        uint64_t self_proc = proc_self();
        int sret = sandbox_escape(self_proc);
        L(sret == 0 ? @"OK Sandbox escaped (R+W filesystem)."
                    : @"WARN sandbox_escape returned %d", sret);

        if (g_stopRequested) {
            g_booting = NO;
            return;
        }

        L(@"RUN 4/6 Initializing Background KeepAlive");
        [[KeepAlive shared] start];
        L(@"OK KeepAlive started.");

        L(@"RUN 5/6 Opening SpringBoard dedicated overlay (staged)");
        boot_start_sb_overlay();
        L(@"OK SpringBoard session pending (background).");

        L(@"RUN 6/6 Starting hidden ESP host (mirror → SpringBoard)");
        boot_start_esp_host();
        L(@"OK ESP host started — draw only via SpringBoard.");
        if (g_stopRequested) {
            SBoardStopOverlay();
            StopESPHost();
            [[KeepAlive shared] stop];
            g_ready = NO;
            g_booting = NO;
            return;
        }
        g_ready = YES;
        g_booting = NO;
    });
}

BOOL kernelBootReady(void) { return g_ready; }

BOOL kernelBootActive(void) { return g_ready || g_booting; }

void kernelBootStop(void) {
    g_stopRequested = YES;
    g_ready = NO;
    if (g_kexploit_ready) SBoardStopOverlay();
    StopESPHost();
    [[KeepAlive shared] stop];
}
