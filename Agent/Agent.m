// Reminders Helper Agent: always running, tiny. It owns the global shortcuts and the
// menu bar icon and opens the Reminders Helper app (panel and Settings) only when needed.
// Written in plain Objective-C (no Swift runtime, no SF Symbols) to keep memory low.
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>

static NSString *const kAppID = @"it.andreaguida.remindershelper";
static NSString *const kAgentID = @"it.andreaguida.remindershelper.agent";
static NSString *const kCommandNote = @"it.andreaguida.remindershelper.command";
static NSString *const kSettingsNote = @"it.andreaguida.remindershelper.settings";
static NSString *const kPauseNote = @"it.andreaguida.remindershelper.pauseHotkeys";
static NSString *const kResumeNote = @"it.andreaguida.remindershelper.resumeHotkeys";
static NSString *const kAgentNote = @"it.andreaguida.remindershelper.agentChanged";
static NSString *const kQuitNote = @"it.andreaguida.remindershelper.quit";

@interface Agent : NSObject <NSApplicationDelegate>
@property (strong) NSStatusItem *statusItem;
@property (strong) NSUserDefaults *defaults;
@property BOOL paused;
- (void)hotKeyPressed:(UInt32)hotKeyID;
@end

static EventHotKeyRef gRefs[2];
static Agent *gAgent;

static OSStatus HotKeyHandler(EventHandlerCallRef next, EventRef event, void *data) {
    EventHotKeyID hk;
    GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof(hk), NULL, &hk);
    UInt32 hid = hk.id;
    dispatch_async(dispatch_get_main_queue(), ^{ [gAgent hotKeyPressed:hid]; });
    return noErr;
}

@implementation Agent

- (BOOL)italian {
    NSString *lang = [self.defaults stringForKey:@"language"] ?: @"system";
    if ([lang isEqualToString:@"it"]) return YES;
    if ([lang isEqualToString:@"en"]) return NO;
    return [[[NSLocale preferredLanguages].firstObject lowercaseString] hasPrefix:@"it"];
}
- (NSString *)L:(NSString *)it :(NSString *)en { return self.italian ? it : en; }

- (NSURL *)mainAppURL {
    // The agent lives in "Reminders Helper.app/Contents/Library/LoginItems/"
    NSURL *u = [NSBundle mainBundle].bundleURL;
    for (int i = 0; i < 4; i++) u = u.URLByDeletingLastPathComponent;
    return u;
}

- (void)applicationDidFinishLaunching:(NSNotification *)n {
    gAgent = self;
    for (NSRunningApplication *a in [NSRunningApplication runningApplicationsWithBundleIdentifier:kAgentID]) {
        if (![a isEqual:[NSRunningApplication currentApplication]] && !a.terminated) { [NSApp terminate:nil]; return; }
    }
    self.defaults = [[NSUserDefaults alloc] initWithSuiteName:kAppID];
    EventTypeSpec spec = { kEventClassKeyboard, kEventHotKeyPressed };
    InstallApplicationEventHandler(&HotKeyHandler, 1, &spec, NULL, NULL);

    NSDistributedNotificationCenter *dnc = [NSDistributedNotificationCenter defaultCenter];
    [dnc addObserver:self selector:@selector(reload) name:kSettingsNote object:nil];
    [dnc addObserver:self selector:@selector(pause) name:kPauseNote object:nil];
    [dnc addObserver:self selector:@selector(resume) name:kResumeNote object:nil];
    [dnc addObserver:self selector:@selector(quitFromApp) name:kQuitNote object:nil];
    [self reload];
}

- (void)quitFromApp { [NSApp terminate:nil]; }
- (void)pause { self.paused = YES; [self reload]; }
- (void)resume { self.paused = NO; [self reload]; }

// Stored shortcut: @[keyCode, modifiers, key], or nil when removed by the user.
- (NSDictionary *)shortcut:(NSString *)key defaultCode:(UInt32)code mods:(UInt32)mods {
    if ([self.defaults objectForKey:@"shortcutsSaved"] == nil)
        return @{ @"keyCode": @(code), @"modifiers": @(mods), @"key": @"R" };
    NSData *data = [self.defaults dataForKey:key];
    if (!data) return nil;
    return [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
}

- (void)reload {
    CFPreferencesAppSynchronize((__bridge CFStringRef)kAppID);
    for (int i = 0; i < 2; i++) if (gRefs[i]) { UnregisterEventHotKey(gRefs[i]); gRefs[i] = NULL; }
    NSDictionary *quick = [self shortcut:@"quickEntryShortcut" defaultCode:15 mods:controlKey | optionKey];
    NSDictionary *aut = [self shortcut:@"autofillShortcut" defaultCode:15 mods:controlKey | optionKey | shiftKey];
    NSMutableArray *conflicts = [NSMutableArray array];
    if (!self.paused) {
        NSArray *all = @[quick ?: [NSNull null], aut ?: [NSNull null]];
        for (int i = 0; i < 2; i++) {
            NSDictionary *s = all[i];
            if ((id)s == [NSNull null]) continue;
            EventHotKeyID hid = { 'RMHP', (UInt32)(i + 1) };
            OSStatus st = RegisterEventHotKey([s[@"keyCode"] unsignedIntValue], [s[@"modifiers"] unsignedIntValue],
                                              hid, GetApplicationEventTarget(), 0, &gRefs[i]);
            if (st != noErr) { gRefs[i] = NULL; [conflicts addObject:@(i + 1)]; }
        }
    }
    if (![[self.defaults arrayForKey:@"hotkeyConflicts"] isEqualToArray:conflicts]) {
        [self.defaults setObject:conflicts forKey:@"hotkeyConflicts"];
        CFPreferencesAppSynchronize((__bridge CFStringRef)kAppID);
        [[NSDistributedNotificationCenter defaultCenter] postNotificationName:kAgentNote object:nil userInfo:nil deliverImmediately:YES];
    }
    [self updateStatusItemQuick:quick autofill:aut];
}

- (void)hotKeyPressed:(UInt32)hid { [self newReminder:hid == 2]; }

// MARK: Menu bar

- (void)apply:(NSDictionary *)s to:(NSMenuItem *)item {
    if (!s) return;
    NSString *key = s[@"key"];
    NSString *eq = [key isEqualToString:@"Space"] ? @" " : (key.length == 1 ? key.lowercaseString : nil);
    if (!eq) return;
    UInt32 m = [s[@"modifiers"] unsignedIntValue];
    NSEventModifierFlags f = 0;
    if (m & cmdKey) f |= NSEventModifierFlagCommand;
    if (m & optionKey) f |= NSEventModifierFlagOption;
    if (m & controlKey) f |= NSEventModifierFlagControl;
    if (m & shiftKey) f |= NSEventModifierFlagShift;
    item.keyEquivalent = eq;
    item.keyEquivalentModifierMask = f;
}

- (NSMenuItem *)item:(NSString *)title action:(SEL)sel key:(NSString *)key {
    NSMenuItem *i = [[NSMenuItem alloc] initWithTitle:title action:sel keyEquivalent:key];
    i.target = self;
    return i;
}

- (void)updateStatusItemQuick:(NSDictionary *)quick autofill:(NSDictionary *)aut {
    // Hidden by default: the light agent uses a third of the memory
    id show = [self.defaults objectForKey:@"showMenuBarIcon"];
    if (!show || ![show boolValue]) {
        // Icon hidden: replace this process with the light agent (no AppKit, much less memory)
        NSString *light = [[NSBundle mainBundle].executablePath.stringByDeletingLastPathComponent
                           stringByAppendingPathComponent:@"RemindersHelperAgent"];
        for (int i = 0; i < 2; i++) if (gRefs[i]) { UnregisterEventHotKey(gRefs[i]); gRefs[i] = NULL; }
        char *argv[] = { (char *)light.fileSystemRepresentation, NULL };
        execv(argv[0], argv);
        return;
    }
    if (!self.statusItem) {
        self.statusItem = [[NSStatusBar systemStatusBar] statusItemWithLength:NSSquareStatusItemLength];
        NSImage *img = [[NSBundle mainBundle] imageForResource:@"MenuBarIcon"];
        img.template = YES;
        img.size = NSMakeSize(18, 18);
        self.statusItem.button.image = img;
    }
    NSMenu *menu = [[NSMenu alloc] init];
    NSMenuItem *n1 = [self item:[self L:@"Nuovo promemoria" :@"New Reminder"] action:@selector(menuNew) key:@""];
    [self apply:quick to:n1]; [menu addItem:n1];
    NSMenuItem *n2 = [self item:[self L:@"Nuovo con Autofill" :@"New with Autofill"] action:@selector(menuAutofill) key:@""];
    [self apply:aut to:n2]; [menu addItem:n2];
    [menu addItem:[NSMenuItem separatorItem]];
    [menu addItem:[self item:[self L:@"Apri Promemoria" :@"Open Reminders"] action:@selector(openReminders) key:@""]];
    [menu addItem:[self item:[self L:@"Impostazioni…" :@"Settings…"] action:@selector(openSettings) key:@","]];
    [menu addItem:[NSMenuItem separatorItem]];
    [menu addItem:[self item:[self L:@"Esci da Reminders Helper" :@"Quit Reminders Helper"] action:@selector(quit) key:@"q"]];
    self.statusItem.menu = menu;
}

- (void)menuNew { [self newReminder:NO]; }
- (void)menuAutofill { [self newReminder:YES]; }

- (void)openReminders {
    NSURL *u = [[NSWorkspace sharedWorkspace] URLForApplicationWithBundleIdentifier:@"com.apple.reminders"];
    if (u) [[NSWorkspace sharedWorkspace] openApplicationAtURL:u configuration:[NSWorkspaceOpenConfiguration configuration] completionHandler:nil];
}

- (void)openSettings { [self launchApp:@[@"--settings"] activate:YES]; }

- (void)quit {
    [[NSDistributedNotificationCenter defaultCenter] postNotificationName:kQuitNote object:nil userInfo:nil deliverImmediately:YES];
    [NSApp terminate:nil];
}

// MARK: Opening the app

- (void)newReminder:(BOOL)autofill {
    NSMutableArray *args = [NSMutableArray arrayWithObject:@"--panel"];
    NSRunningApplication *front = [NSWorkspace sharedWorkspace].frontmostApplication;
    if (autofill && front && ![front.bundleIdentifier isEqualToString:kAppID]) {
        [args addObjectsFromArray:@[@"--autofill", [NSString stringWithFormat:@"%d", front.processIdentifier]]];
    }
    [self launchApp:args activate:NO];
}

- (void)launchApp:(NSArray *)args activate:(BOOL)activate {
    for (NSRunningApplication *a in [NSRunningApplication runningApplicationsWithBundleIdentifier:kAppID]) {
        if (!a.terminated) {
            [[NSDistributedNotificationCenter defaultCenter] postNotificationName:kCommandNote
                object:[args componentsJoinedByString:@" "] userInfo:nil deliverImmediately:YES];
            return;
        }
    }
    NSWorkspaceOpenConfiguration *cfg = [NSWorkspaceOpenConfiguration configuration];
    cfg.arguments = args;
    cfg.activates = activate;
    cfg.addsToRecentItems = NO;
    [[NSWorkspace sharedWorkspace] openApplicationAtURL:self.mainAppURL configuration:cfg completionHandler:nil];
}

@end

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        Agent *delegate = [[Agent alloc] init];
        app.delegate = delegate;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        [app run];
    }
    return 0;
}
