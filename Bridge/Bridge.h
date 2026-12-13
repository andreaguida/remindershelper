#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Sets the URL field of a reminder (the link shown in the Reminders app).
/// EventKit has no public API for it, so this uses the system ReminderKit framework
/// at runtime. Returns NO if anything is unavailable; the caller then falls back to the notes.
BOOL RHSetReminderURL(NSString *reminderID, NSURL *url);

NS_ASSUME_NONNULL_END
