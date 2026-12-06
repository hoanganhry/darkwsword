/*
 * ZKGuardExample.m — v2
 *
 * Điểm khác biệt so với v1: KHÔNG kiểm tra "đã nhập key chưa" để mở menu.
 * Thứ quyết định là *vé* (lease) do server cấp sau khi lib chứng minh nó đang chạy.
 *
 * Luồng đúng:
 *   1. App khởi động -> ZKGInit + ZKGStart
 *   2. Menu chỉ dựng nội dung khi ZKGFeatureAllowed("menu") == 1
 *   3. Mọi request API thật -> gắn header X-ZKG-Lease lấy từ ZKGLeaseToken()
 *
 * Kẻ patch bỏ hộp nhập key sẽ có app "mở" nhưng không có vé -> server trả 403.
 */

#import <UIKit/UIKit.h>
#import "ZKGuard.h"

/* ------------------------------------------------------------------ */
/* 1. Khởi tạo                                                         */
/* ------------------------------------------------------------------ */

static void ZKGShowBlocked(ZKGState state, const char *code, const char *message) {
    NSString *text = message ? [NSString stringWithUTF8String:message] : @"Ứng dụng đã bị khóa.";
    NSString *codeText = code ? [NSString stringWithUTF8String:code] : @"";

    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *window = UIApplication.sharedApplication.keyWindow;
        UIViewController *top = window.rootViewController;
        while (top.presentedViewController) top = top.presentedViewController;
        if (!top) return;

        UIAlertController *alert = [UIAlertController
            alertControllerWithTitle:@"Đã khóa"
                             message:[NSString stringWithFormat:@"%@\n(%@)", text, codeText]
                      preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleDefault handler:nil]];
        [top presentViewController:alert animated:YES completion:nil];
    });
}

void ZKGuardSetup(NSString *licenseKey, NSString *deviceId) {
    ZKGConfig cfg = {0};
    cfg.base_url      = "https://sever-1niw.onrender.com";
    cfg.client_secret = "THAY_BANG_SECRET_LUC_BUILD";   // khớp policy.client_secret trên server
    cfg.key           = licenseKey.UTF8String;
    cfg.device_id     = deviceId.UTF8String;
    cfg.package_id    = "PatchPro";
    cfg.app_version   = "2.0.0";                        // ĐỔI mỗi lần phát hành
    cfg.module_name   = "PatchPro";
    cfg.strict        = 1;
    cfg.enforce_on_launch = 1;

    ZKGInit(&cfg);
    ZKGSetBlockHandler(ZKGShowBlocked);
    ZKGStart();      // luồng nền: boot -> attest -> heartbeat
    ZKGCheck();      // kiểm tra ngay, ~200ms
}

/* Người dùng nhập key mới -> không cần khởi tạo lại toàn bộ */
void ZKGuardSwitchKey(NSString *newKey) {
    ZKGSetKey(newKey.UTF8String);
    ZKGCheck();
}

/* ------------------------------------------------------------------ */
/* 2. Chặn theo dữ liệu, không theo "đã nhập key"                      */
/* ------------------------------------------------------------------ */

/* Dựng menu: trả về mảng rỗng nếu chưa được phép.
 * Nhờ vậy, kể cả khi bị patch để bỏ qua bước nhập key, menu vẫn trắng. */
NSArray *ZKGuardMenuItems(void) {
    if (!ZKGFeatureAllowed("menu")) {
        NSLog(@"[ZKGuard] menu bị chặn: %s", ZKGLastCode());
        return @[];
    }
    if (!ZKGLeaseValid()) {
        NSLog(@"[ZKGuard] chưa có vé hợp lệ");
        return @[];
    }
    return @[ @"Tính năng A", @"Tính năng B", @"Cài đặt" ];
}

/* ------------------------------------------------------------------ */
/* 3. Gắn vé vào request API thật                                      */
/* ------------------------------------------------------------------ */

NSMutableURLRequest *ZKGuardSignRequest(NSURL *url) {
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    NSString *lease = [NSString stringWithUTF8String:ZKGLeaseToken()];
    if (lease.length) {
        [req setValue:lease forHTTPHeaderField:@ZKG_HEADER_LEASE];
    }
    NSString *device = [NSString stringWithUTF8String:ZKGDeviceCode()];
    if (device.length) {
        [req setValue:device forHTTPHeaderField:@ZKG_HEADER_DEVICE];
    }
    return req;
}

/* ------------------------------------------------------------------ */
/* 4. Báo sự kiện / lấy baseline                                       */
/* ------------------------------------------------------------------ */

void ZKGuardOnTamper(NSString *reason) {
    ZKGReport("manual_tamper", reason.UTF8String);
}

void ZKGuardPrintSnapshot(void) {
    char buffer[4096];
    if (ZKGIntegritySnapshot(buffer, sizeof(buffer)) == 0) {
        NSLog(@"[ZKGuard] snapshot = %s", buffer);
        /* copy host_text_sha256 / self_text_sha256 vào tab Baseline */
    }
}
