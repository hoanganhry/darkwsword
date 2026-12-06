/* zkg_bridge.m — cầu nối Objective-C: HTTP, Keychain, thông tin thiết bị, JSON.
 * Không #import SDK: tự khai báo tối thiểu để build được ngoài Xcode. */
#include "zkg_internal.h"

/* ---------------- Khai báo lớp tối thiểu ---------------- */

typedef signed char BOOL;
typedef struct zkg_selector *SEL;

__attribute__((objc_root_class))
@interface ZKGObject { void *isa; } @end

@interface ZKGObject (ZKGRoot)
+ (instancetype)alloc;
- (instancetype)init;
- (void)release;
- (BOOL)respondsToSelector:(SEL)selector;
@end

@interface NSString : ZKGObject
+ (instancetype)stringWithUTF8String:(const char *)s;
- (const char *)UTF8String;
- (id)dataUsingEncoding:(unsigned long)encoding;
- (instancetype)initWithData:(id)data encoding:(unsigned long)encoding;
@end

@interface NSData : ZKGObject
+ (instancetype)dataWithBytes:(const void *)bytes length:(unsigned long)length;
- (const void *)bytes;
- (unsigned long)length;
@end

@interface NSURL : ZKGObject
+ (instancetype)URLWithString:(NSString *)s;
@end

@interface NSURLRequest : ZKGObject @end

@interface NSMutableURLRequest : NSURLRequest
+ (instancetype)requestWithURL:(NSURL *)url;
- (void)setHTTPMethod:(NSString *)method;
- (void)setHTTPBody:(NSData *)body;
- (void)setValue:(NSString *)value forHTTPHeaderField:(NSString *)field;
- (void)setTimeoutInterval:(double)seconds;
@end

@interface NSURLSessionDataTask : ZKGObject
- (void)resume;
@end

@interface NSURLSession : ZKGObject
+ (instancetype)sharedSession;
- (NSURLSessionDataTask *)dataTaskWithRequest:(NSURLRequest *)request
                            completionHandler:(void (^)(NSData *data, id response, id error))handler;
@end

@interface NSDictionary : ZKGObject
- (id)objectForKey:(id)key;
@end

@interface NSMutableDictionary : NSDictionary
+ (instancetype)dictionary;
- (void)setObject:(id)value forKey:(id)key;
@end

@interface NSArray : ZKGObject
- (unsigned long)count;
- (id)objectAtIndex:(unsigned long)index;
@end

@interface NSNumber : ZKGObject
- (double)doubleValue;
- (long long)longLongValue;
- (int)intValue;
- (BOOL)boolValue;
- (NSString *)stringValue;
@end

@interface NSUUID : ZKGObject
- (NSString *)UUIDString;
@end

@interface UIDevice : ZKGObject
+ (instancetype)currentDevice;
- (NSString *)systemVersion;
- (NSUUID *)identifierForVendor;
@end

@interface NSJSONSerialization : ZKGObject
+ (id)JSONObjectWithData:(NSData *)data options:(unsigned long)options error:(id *)error;
@end

/* ---------------- dispatch ---------------- */

typedef void *zkg_queue_t;
typedef void *zkg_semaphore_t;
extern zkg_queue_t dispatch_get_main_queue(void);
extern void dispatch_async(zkg_queue_t queue, void (^block)(void));
extern zkg_semaphore_t dispatch_semaphore_create(long value);
extern long dispatch_semaphore_wait(zkg_semaphore_t semaphore, unsigned long long timeout);
extern long dispatch_semaphore_signal(zkg_semaphore_t semaphore);
extern unsigned long long dispatch_time(unsigned long long when, long long delta);

#define ZKG_TIME_FOREVER (~0ull)

/* ---------------- Security framework ---------------- */

extern const void *kSecClass;
extern const void *kSecClassGenericPassword;
extern const void *kSecAttrService;
extern const void *kSecAttrAccount;
extern const void *kSecValueData;
extern const void *kSecReturnData;
extern const void *kSecMatchLimit;
extern const void *kSecMatchLimitOne;
extern const void *kSecAttrAccessible;
extern const void *kSecAttrAccessibleAfterFirstUnlock;

extern int32_t SecItemAdd(const void *attributes, void **result);
extern int32_t SecItemCopyMatching(const void *query, void **result);
extern int32_t SecItemUpdate(const void *query, const void *attributesToUpdate);
extern int32_t SecItemDelete(const void *query);

#define ZKG_ERR_SEC_SUCCESS 0
#define ZKG_ERR_SEC_NOT_FOUND (-25300)
#define ZKG_NS_UTF8 4UL

/* ---------------- sysctl ---------------- */

extern int sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
extern const void *kCFBooleanTrue;
extern const char *object_getClassName(id object);

static char *zkg_sysctl_string(const char *name) {
    size_t size = 0;
    if (sysctlbyname(name, 0, &size, 0, 0) != 0 || size == 0) return 0;
    char *buf = (char *)malloc(size + 1);
    if (!buf) return 0;
    if (sysctlbyname(name, buf, &size, 0, 0) != 0) { free(buf); return 0; }
    buf[size] = '\0';
    return buf;
}

/* ---------------- HTTP ---------------- */

char *zkg_http_post(const char *url, const char *body,
                    const char *ts, const char *nonce, const char *sig,
                    int timeout_seconds) {
    if (!url || !body) return 0;

    __block char *output = 0;
    zkg_semaphore_t sem = dispatch_semaphore_create(0);

    @autoreleasepool {
        NSURL *nsurl = [NSURL URLWithString:[NSString stringWithUTF8String:url]];
        if (!nsurl) return 0;

        NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:nsurl];
        [req setHTTPMethod:[NSString stringWithUTF8String:"POST"]];
        [req setHTTPBody:[NSData dataWithBytes:body length:strlen(body)]];
        [req setValue:[NSString stringWithUTF8String:"application/json"]
   forHTTPHeaderField:[NSString stringWithUTF8String:"Content-Type"]];
        [req setValue:[NSString stringWithUTF8String:"application/json"]
   forHTTPHeaderField:[NSString stringWithUTF8String:"Accept"]];
        [req setTimeoutInterval:(double)(timeout_seconds > 0 ? timeout_seconds : 15)];

        if (ts && nonce && sig) {
            [req setValue:[NSString stringWithUTF8String:ts]
       forHTTPHeaderField:[NSString stringWithUTF8String:"X-ZKG-Ts"]];
            [req setValue:[NSString stringWithUTF8String:nonce]
       forHTTPHeaderField:[NSString stringWithUTF8String:"X-ZKG-Nonce"]];
            [req setValue:[NSString stringWithUTF8String:sig]
       forHTTPHeaderField:[NSString stringWithUTF8String:"X-ZKG-Sig"]];
        }

        NSURLSession *session = [NSURLSession sharedSession];
        id task = [session dataTaskWithRequest:req
                   completionHandler:^(NSData *data, id response, id error) {
            if (data && [data length] > 0) {
                unsigned long len = [data length];
                char *copy = (char *)malloc(len + 1);
                if (copy) {
                    memcpy(copy, [data bytes], len);
                    copy[len] = '\0';
                    output = copy;
                }
            }
            dispatch_semaphore_signal(sem);
        }];
        if (!task) return 0;
        [task resume];

        long long wait_ns = (long long)(((timeout_seconds > 0 ? timeout_seconds : 15) + 3) * 1000000000LL);
        unsigned long long deadline = dispatch_time(0, wait_ns); /* DISPATCH_TIME_NOW + relative timeout */
        dispatch_semaphore_wait(sem, deadline);
    }

    return output;
}

/* ---------------- Keychain ---------------- */

char *zkg_kc_get(const char *service, const char *account) {
    if (!service || !account) return 0;
    char *value = 0;

    @autoreleasepool {
        NSMutableDictionary *query = [NSMutableDictionary dictionary];
        [query setObject:(id)kSecClass forKey:(id)kSecClassGenericPassword];
        [query setObject:[NSString stringWithUTF8String:service] forKey:(id)kSecAttrService];
        [query setObject:[NSString stringWithUTF8String:account] forKey:(id)kSecAttrAccount];
        [query setObject:(id)kSecMatchLimitOne forKey:(id)kSecMatchLimit];
        [query setObject:(id)kCFBooleanTrue forKey:(id)kSecReturnData];

        void *result = 0;
        int32_t status = SecItemCopyMatching((const void *)query, &result);
        if (status == ZKG_ERR_SEC_SUCCESS && result) {
            NSData *data = (NSData *)result;
            unsigned long len = [data length];
            NSString *str = [[NSString alloc] initWithData:data encoding:ZKG_NS_UTF8];
            if (str && len > 0) {
                const char *utf8 = [str UTF8String];
                if (utf8) value = strdup(utf8);
            }
        }
    }
    return value;
}

int zkg_kc_set(const char *service, const char *account, const char *value) {
    if (!service || !account || !value) return -1;
    int result = -1;

    @autoreleasepool {
        NSData *data = [[NSString stringWithUTF8String:value] dataUsingEncoding:ZKG_NS_UTF8];

        NSMutableDictionary *query = [NSMutableDictionary dictionary];
        [query setObject:(id)kSecClass forKey:(id)kSecClassGenericPassword];
        [query setObject:[NSString stringWithUTF8String:service] forKey:(id)kSecAttrService];
        [query setObject:[NSString stringWithUTF8String:account] forKey:(id)kSecAttrAccount];

        NSMutableDictionary *attrs = [NSMutableDictionary dictionary];
        [attrs setObject:data forKey:(id)kSecValueData];

        int32_t status = SecItemUpdate((const void *)query, (const void *)attrs);
        if (status == ZKG_ERR_SEC_NOT_FOUND) {
            NSMutableDictionary *insert = [NSMutableDictionary dictionary];
            [insert setObject:(id)kSecClass forKey:(id)kSecClassGenericPassword];
            [insert setObject:[NSString stringWithUTF8String:service] forKey:(id)kSecAttrService];
            [insert setObject:[NSString stringWithUTF8String:account] forKey:(id)kSecAttrAccount];
            [insert setObject:data forKey:(id)kSecValueData];
            [insert setObject:(id)kSecAttrAccessibleAfterFirstUnlock forKey:(id)kSecAttrAccessible];
            status = SecItemAdd((const void *)insert, 0);
        }
        result = (status == ZKG_ERR_SEC_SUCCESS) ? 0 : (int)status;
    }
    return result;
}

int zkg_kc_delete(const char *service, const char *account) {
    if (!service || !account) return -1;
    int result = -1;
    @autoreleasepool {
        NSMutableDictionary *query = [NSMutableDictionary dictionary];
        [query setObject:(id)kSecClass forKey:(id)kSecClassGenericPassword];
        [query setObject:[NSString stringWithUTF8String:service] forKey:(id)kSecAttrService];
        [query setObject:[NSString stringWithUTF8String:account] forKey:(id)kSecAttrAccount];
        int32_t status = SecItemDelete((const void *)query);
        result = (status == ZKG_ERR_SEC_SUCCESS || status == ZKG_ERR_SEC_NOT_FOUND) ? 0 : (int)status;
    }
    return result;
}

/* ---------------- Thông tin thiết bị ---------------- */

char *zkg_device_model(void) {
    char *model = zkg_sysctl_string("hw.machine");
    if (model) return model;
    return strdup("unknown");
}

char *zkg_os_version(void) {
    char *version = 0;
    @autoreleasepool {
        NSString *v = [[UIDevice currentDevice] systemVersion];
        if (v) {
            const char *utf8 = [v UTF8String];
            if (utf8) version = strdup(utf8);
        }
    }
    if (version) return version;
    char *fallback = zkg_sysctl_string("kern.osversion");
    return fallback ? fallback : strdup("unknown");
}

char *zkg_idfv(void) {
    char *value = 0;
    @autoreleasepool {
        NSUUID *uuid = [[UIDevice currentDevice] identifierForVendor];
        if (uuid) {
            NSString *str = [uuid UUIDString];
            if (str) {
                const char *utf8 = [str UTF8String];
                if (utf8) value = strdup(utf8);
            }
        }
    }
    return value;
}

/* ---------------- JSON ---------------- */

static id zkg_json_walk(const char *json, const char *path) {
    if (!json) return 0;
    NSData *data = [NSData dataWithBytes:json length:strlen(json)];
    id error = 0;
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:&error];
    if (!root || !path || !path[0]) return root;

    id current = root;
    const char *p = path;
    while (*p) {
        char segment[128];
        size_t i = 0;
        while (*p && *p != '.' && i < sizeof(segment) - 1) segment[i++] = *p++;
        segment[i] = '\0';
        if (*p == '.') p++;

        if (!current) return 0;

        int isIndex = (i > 0);
        for (size_t k = 0; k < i; k++) {
            if (segment[k] < '0' || segment[k] > '9') { isIndex = 0; break; }
        }
        if (isIndex) {
            unsigned long index = 0;
            for (size_t k = 0; k < i; k++) index = index * 10 + (unsigned long)(segment[k] - '0');
            NSArray *array = (NSArray *)current;
            if (index >= [array count]) return 0;
            current = [array objectAtIndex:index];
        } else {
            NSDictionary *dict = (NSDictionary *)current;
            NSString *key = [NSString stringWithUTF8String:segment];
            current = [dict objectForKey:key];
        }
    }
    return current;
}

char *zkg_json_string(const char *json, const char *path) {
    @autoreleasepool {
        id value = zkg_json_walk(json, path);
        if (!value) return 0;
        const char *cls = object_getClassName(value);
        if (cls && strstr(cls, "Number")) {
            NSString *s = [(NSNumber *)value stringValue];
            if (s) { const char *u = [s UTF8String]; if (u) return strdup(u); }
        } else {
            const char *u = [(NSString *)value UTF8String];
            if (u) return strdup(u);
        }
    }
    return 0;
}

double zkg_json_number(const char *json, const char *path) {
    @autoreleasepool {
        id value = zkg_json_walk(json, path);
        if (!value) return 0.0;
        if ([(id)value respondsToSelector:@selector(doubleValue)]) {
            return [(NSNumber *)value doubleValue];
        }
    }
    return 0.0;
}

int zkg_json_bool(const char *json, const char *path) {
    @autoreleasepool {
        id value = zkg_json_walk(json, path);
        if (!value) return 0;
        if ([(id)value respondsToSelector:@selector(boolValue)]) {
            return [(NSNumber *)value boolValue] ? 1 : 0;
        }
    }
    return 0;
}

/* ---------------- main thread ---------------- */

void zkg_main_thread_call(void (*fn)(void *), void *ctx) {
    if (!fn) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        fn(ctx);
    });
}
