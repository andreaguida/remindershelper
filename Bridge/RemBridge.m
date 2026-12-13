#import "Bridge.h"
#import <dlfcn.h>

@interface NSObject (RHReminderKit)
- (id)initUserInteractive:(BOOL)interactive;
+ (id)objectIDWithUUID:(NSUUID *)uuid;
- (id)fetchReminderWithObjectID:(id)objectID error:(NSError **)error;
- (id)initWithStore:(id)store;
- (id)updateReminder:(id)reminder;
- (id)attachmentContext;
- (void)setURLAttachmentWithURL:(NSURL *)url;
- (BOOL)saveSynchronouslyWithError:(NSError **)error;
@end

BOOL RHSetReminderURL(NSString *reminderID, NSURL *url) {
    static id store = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        if (dlopen("/System/Library/PrivateFrameworks/ReminderKit.framework/ReminderKit", RTLD_NOW)) {
            Class storeClass = NSClassFromString(@"REMStore");
            if ([storeClass instancesRespondToSelector:@selector(initUserInteractive:)]) {
                store = [[storeClass alloc] initUserInteractive:YES];
            }
        }
    });
    @try {
        Class remClass = NSClassFromString(@"REMReminder");
        Class reqClass = NSClassFromString(@"REMSaveRequest");
        NSUUID *uuid = [[NSUUID alloc] initWithUUIDString:reminderID];
        if (!store || !remClass || !reqClass || !uuid) return NO;
        if (![remClass respondsToSelector:@selector(objectIDWithUUID:)]) return NO;
        id oid = [remClass objectIDWithUUID:uuid];
        NSError *err = nil;
        id rem = [store fetchReminderWithObjectID:oid error:&err];
        if (!rem) return NO;
        id req = [[reqClass alloc] initWithStore:store];
        id item = [req updateReminder:rem];
        id ctx = [item attachmentContext];
        if (![ctx respondsToSelector:@selector(setURLAttachmentWithURL:)]) return NO;
        [ctx setURLAttachmentWithURL:url];
        return [req saveSynchronouslyWithError:&err];
    } @catch (NSException *e) {
        return NO;
    }
}
