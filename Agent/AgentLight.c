// Reminders Helper Agent, light version: used when the menu bar icon is hidden.
// Plain C with Carbon and CoreFoundation only, no AppKit: about 20 MB of real memory,
// like the helpers of other task managers. When the icon is turned on it replaces itself
// (execv, same process) with the AppKit version, RemindersHelperAgentMenu.
#include <Carbon/Carbon.h>
#include <CoreFoundation/CoreFoundation.h>
#include <libproc.h>
#include <spawn.h>
#include <unistd.h>
#include <string.h>
#include <stdio.h>

extern char **environ;

#define APP_ID CFSTR("it.andreaguida.remindershelper")
static const char *kCommandNote = "it.andreaguida.remindershelper.command";

static EventHotKeyRef gRefs[2];
static int gPaused = 0;
static char gAgentDir[PATH_MAX];   // .../Agent.app/Contents/MacOS
static char gMainApp[PATH_MAX];    // .../Reminders Helper.app

static CFNotificationCenterRef dnc(void) { return CFNotificationCenterGetDistributedCenter(); }

static void post(const char *name, const char *object) {
    CFStringRef n = CFStringCreateWithCString(NULL, name, kCFStringEncodingUTF8);
    CFStringRef o = object ? CFStringCreateWithCString(NULL, object, kCFStringEncodingUTF8) : NULL;
    CFNotificationCenterPostNotification(dnc(), n, o, NULL, true);
    CFRelease(n); if (o) CFRelease(o);
}

static int boolPref(CFStringRef key, int def) {
    Boolean valid = false;
    Boolean v = CFPreferencesGetAppBooleanValue(key, APP_ID, &valid);
    return valid ? v : def;
}

// Shortcut stored as JSON data {"keyCode":15,"modifiers":6144,"key":"R"}; 0 = removed by the user
static int loadShortcut(CFStringRef key, UInt32 defCode, UInt32 defMods, UInt32 *code, UInt32 *mods) {
    CFPropertyListRef saved = CFPreferencesCopyAppValue(CFSTR("shortcutsSaved"), APP_ID);
    if (!saved) { *code = defCode; *mods = defMods; return 1; }
    CFRelease(saved);
    CFDataRef data = CFPreferencesCopyAppValue(key, APP_ID);
    if (!data || CFGetTypeID(data) != CFDataGetTypeID()) { if (data) CFRelease(data); return 0; }
    char buf[256] = {0};
    CFIndex len = CFDataGetLength(data); if (len > 255) len = 255;
    memcpy(buf, CFDataGetBytePtr(data), len);
    CFRelease(data);
    char *k = strstr(buf, "\"keyCode\":"), *m = strstr(buf, "\"modifiers\":");
    if (!k || !m) return 0;
    *code = (UInt32)strtoul(k + 10, NULL, 10);
    *mods = (UInt32)strtoul(m + 12, NULL, 10);
    return 1;
}

static void switchToMenuAgent(void) {
    char path[PATH_MAX];
    snprintf(path, sizeof path, "%s/RemindersHelperAgentMenu", gAgentDir);
    char *argv[] = { path, NULL };
    execv(path, argv);
}

static void reload(void) {
    CFPreferencesAppSynchronize(APP_ID);
    if (boolPref(CFSTR("showMenuBarIcon"), 1)) { switchToMenuAgent(); return; }
    for (int i = 0; i < 2; i++) if (gRefs[i]) { UnregisterEventHotKey(gRefs[i]); gRefs[i] = NULL; }
    if (gPaused) return;
    CFStringRef keys[2] = { CFSTR("quickEntryShortcut"), CFSTR("autofillShortcut") };
    UInt32 defMods[2] = { controlKey | optionKey, controlKey | optionKey | shiftKey };
    CFMutableArrayRef conflicts = CFArrayCreateMutable(NULL, 0, &kCFTypeArrayCallBacks);
    for (int i = 0; i < 2; i++) {
        UInt32 code, mods;
        if (!loadShortcut(keys[i], 15, defMods[i], &code, &mods)) continue;
        EventHotKeyID hid = { 'RMHP', (UInt32)(i + 1) };
        if (RegisterEventHotKey(code, mods, hid, GetApplicationEventTarget(), 0, &gRefs[i]) != noErr) {
            gRefs[i] = NULL;
            int n = i + 1;
            CFNumberRef num = CFNumberCreate(NULL, kCFNumberIntType, &n);
            CFArrayAppendValue(conflicts, num); CFRelease(num);
        }
    }
    CFPreferencesSetAppValue(CFSTR("hotkeyConflicts"), conflicts, APP_ID);
    CFPreferencesAppSynchronize(APP_ID);
    CFRelease(conflicts);
    post("it.andreaguida.remindershelper.agentChanged", NULL);
}

static int appIsRunning(void) {
    char exe[PATH_MAX];
    snprintf(exe, sizeof exe, "%s/Contents/MacOS/RemindersHelper", gMainApp);
    int n = proc_listallpids(NULL, 0);
    pid_t *pids = calloc(n + 16, sizeof(pid_t));
    n = proc_listallpids(pids, (int)((n + 16) * sizeof(pid_t)));
    int found = 0;
    for (int i = 0; i < n && !found; i++) {
        char p[PROC_PIDPATHINFO_MAXSIZE];
        if (proc_pidpath(pids[i], p, sizeof p) > 0 && strcmp(p, exe) == 0) found = 1;
    }
    free(pids);
    return found;
}

static void launchApp(const char *args) {
    if (appIsRunning()) { post(kCommandNote, args); return; }
    // open -g: start without stealing focus from the app you're in
    char *argv[8]; int c = 0;
    argv[c++] = "/usr/bin/open"; argv[c++] = "-g"; argv[c++] = gMainApp; argv[c++] = "--args";
    char a1[32] = {0}, a2[32] = {0};
    sscanf(args, "%31s %31s", a1, a2);
    if (a1[0]) argv[c++] = a1;
    if (a2[0]) argv[c++] = a2;
    argv[c] = NULL;
    pid_t pid;
    posix_spawn(&pid, "/usr/bin/open", NULL, NULL, argv, environ);
}

static OSStatus hotKeyHandler(EventHandlerCallRef next, EventRef event, void *data) {
    EventHotKeyID hk;
    GetEventParameter(event, kEventParamDirectObject, typeEventHotKeyID, NULL, sizeof hk, NULL, &hk);
    launchApp(hk.id == 2 ? "--panel --autofill" : "--panel");
    return noErr;
}

static void onNote(CFNotificationCenterRef c, void *obs, CFNotificationName name, const void *o, CFDictionaryRef u) {
    char n[128] = {0};
    CFStringGetCString(name, n, sizeof n, kCFStringEncodingUTF8);
    if (strstr(n, ".quit")) exit(0);
    if (strstr(n, ".pauseHotkeys")) gPaused = 1;
    if (strstr(n, ".resumeHotkeys")) gPaused = 0;
    reload();
}

static int anotherAgentRunning(void) {
    char me[PROC_PIDPATHINFO_MAXSIZE]; proc_pidpath(getpid(), me, sizeof me);
    char menu[PATH_MAX]; snprintf(menu, sizeof menu, "%s/RemindersHelperAgentMenu", gAgentDir);
    int n = proc_listallpids(NULL, 0);
    pid_t *pids = calloc(n + 16, sizeof(pid_t));
    n = proc_listallpids(pids, (int)((n + 16) * sizeof(pid_t)));
    int found = 0;
    for (int i = 0; i < n && !found; i++) {
        if (pids[i] == getpid()) continue;
        char p[PROC_PIDPATHINFO_MAXSIZE];
        if (proc_pidpath(pids[i], p, sizeof p) > 0 && (strcmp(p, me) == 0 || strcmp(p, menu) == 0)) found = 1;
    }
    free(pids);
    return found;
}

int main(int argc, char *argv[]) {
    char me[PROC_PIDPATHINFO_MAXSIZE];
    proc_pidpath(getpid(), me, sizeof me);
    strlcpy(gAgentDir, me, sizeof gAgentDir);
    *strrchr(gAgentDir, '/') = 0;
    // .../Reminders Helper.app/Contents/Library/LoginItems/Agent.app/Contents/MacOS
    strlcpy(gMainApp, gAgentDir, sizeof gMainApp);
    for (int i = 0; i < 6; i++) *strrchr(gMainApp, '/') = 0;

    if (anotherAgentRunning()) return 0;

    EventTypeSpec spec = { kEventClassKeyboard, kEventHotKeyPressed };
    InstallApplicationEventHandler(&hotKeyHandler, 1, &spec, NULL, NULL);
    const char *names[] = { "it.andreaguida.remindershelper.settings", "it.andreaguida.remindershelper.pauseHotkeys",
                            "it.andreaguida.remindershelper.resumeHotkeys", "it.andreaguida.remindershelper.quit" };
    for (int i = 0; i < 4; i++) {
        CFStringRef n = CFStringCreateWithCString(NULL, names[i], kCFStringEncodingUTF8);
        CFNotificationCenterAddObserver(dnc(), NULL, onNote, n, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
        CFRelease(n);
    }
    reload();

    EventTargetRef dispatcher = GetEventDispatcherTarget();
    for (;;) {
        EventRef ev;
        if (ReceiveNextEvent(0, NULL, kEventDurationForever, true, &ev) == noErr) {
            SendEventToEventTarget(ev, dispatcher);
            ReleaseEvent(ev);
        }
    }
}
