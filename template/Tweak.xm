#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <sys/stat.h>
#import <unistd.h>
#import <stdio.h>
#import <string.h>
#import <spawn.h>
#import <sys/wait.h>
#import <sys/types.h>
#import <sys/param.h>
#import <fcntl.h>
#import <stdint.h>
#import <mach/mach.h>
#import <mach/vm_map.h>
#import <pthread.h>
#import <signal.h>
#import <stdbool.h>
#import <crt_externs.h>
#import "Macros.h"

using namespace KittyMemory;

static bool g_antiCheatInitialized = false;
static void* (*orig_dlopen)(const char*, int) = NULL;
static FILE* (*orig_fopen)(const char*, const char*) = NULL;
static int (*orig_access)(const char*, int) = NULL;
static int (*orig_stat)(const char*, struct stat*) = NULL;
static int (*orig_fstatat)(int, const char*, struct stat*, int) = NULL;
static pid_t (*orig_fork)(void) = NULL;
static int (*orig_kill)(pid_t, int) = NULL;

static void hideDyldInsertLibraries() {
    char **environ = *_NSGetEnviron();
    for (char **env = environ; *env; env++) {
        if (strncmp(*env, "DYLD_INSERT_LIBRARIES", 21) == 0) {
            **env = '\0';
        }
        if (strncmp(*env, "DYLD_LIBRARY_PATH", 17) == 0) {
            **env = '\0';
        }
    }
}

static void* my_dlopen(const char* path, int mode) {
    if (path && (strstr(path, "Substrate") || strstr(path, "Cydia") || strstr(path, "MobileSubstrate") ||
                 strstr(path, "Substitute") || strstr(path, "libsubstrate") || strstr(path, "frida") ||
                 strstr(path, "cynject") || strstr(path, "tweak") || strstr(path, ".dylib"))) {
        errno = ENOENT;
        return NULL;
    }
    return orig_dlopen ? orig_dlopen(path, mode) : dlopen(path, mode);
}

static FILE* my_fopen(const char* path, const char* mode) {
    if (path) {
        const char* jailbreakPaths[] = {
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Applications/Zebra.app",
            "/Applications/Installer.app",
            "/bin/bash",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt",
            "/private/var/lib/cydia",
            "/private/var/stash",
            "/private/var/tmp/cydia.log",
            "/private/var/log/syslog",
            "/private/var/mobile/Library/Preferences/com.saurik.Cydia.plist",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/Library/MobileSubstrate/DynamicLibraries",
            "/usr/lib/libsubstrate.dylib",
            "/var/jb",
            "/var/jb/usr/lib/libsubstrate.dylib",
            "/var/jb/usr/bin/cycript",
            "/var/jb/usr/bin/frida-server",
            "/var/jb/usr/lib/frida",
            "/.installed_unc0ver",
            "/.bootstrapped_electra",
            "/.cydia_no_stash",
            "/private/var/mobile/Library/SBSettings/Themes",
            NULL
        };

        for (int i = 0; jailbreakPaths[i]; i++) {
            if (strstr(path, jailbreakPaths[i])) {
                errno = ENOENT;
                return NULL;
            }
        }
    }
    return orig_fopen ? orig_fopen(path, mode) : fopen(path, mode);
}

static int my_access(const char* path, int mode) {
    if (path) {
        const char* jailbreakPaths[] = {
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Applications/Zebra.app",
            "/bin/bash",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt",
            "/private/var/lib/cydia",
            "/private/var/stash",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/Library/MobileSubstrate/DynamicLibraries",
            "/usr/lib/libsubstrate.dylib",
            "/var/jb",
            "/.installed_unc0ver",
            "/.bootstrapped_electra",
            NULL
        };

        for (int i = 0; jailbreakPaths[i]; i++) {
            if (strcmp(path, jailbreakPaths[i]) == 0) {
                errno = ENOENT;
                return -1;
            }
        }
    }
    return orig_access ? orig_access(path, mode) : access(path, mode);
}

static int my_stat(const char* path, struct stat* buf) {
    if (path) {
        const char* jailbreakPaths[] = {
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Applications/Zebra.app",
            "/bin/bash",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt",
            "/private/var/lib/cydia",
            "/private/var/stash",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/Library/MobileSubstrate/DynamicLibraries",
            "/usr/lib/libsubstrate.dylib",
            "/var/jb",
            "/.installed_unc0ver",
            "/.bootstrapped_electra",
            NULL
        };

        for (int i = 0; jailbreakPaths[i]; i++) {
            if (strcmp(path, jailbreakPaths[i]) == 0) {
                errno = ENOENT;
                return -1;
            }
        }
    }
    return orig_stat ? orig_stat(path, buf) : stat(path, buf);
}

static int my_fstatat(int dirfd, const char* path, struct stat* buf, int flags) {
    if (path) {
        const char* jailbreakPaths[] = {
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Applications/Zebra.app",
            "/bin/bash",
            "/usr/sbin/sshd",
            "/etc/apt",
            "/private/var/lib/apt",
            "/private/var/lib/cydia",
            "/private/var/stash",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/Library/MobileSubstrate/DynamicLibraries",
            "/usr/lib/libsubstrate.dylib",
            "/var/jb",
            "/.installed_unc0ver",
            "/.bootstrapped_electra",
            NULL
        };

        for (int i = 0; jailbreakPaths[i]; i++) {
            if (strcmp(path, jailbreakPaths[i]) == 0) {
                errno = ENOENT;
                return -1;
            }
        }
    }
    return orig_fstatat ? orig_fstatat(dirfd, path, buf, flags) : fstatat(dirfd, path, buf, flags);
}

static pid_t my_fork(void) {
    return -1;
}

static int my_kill(pid_t pid, int sig) {
    return 0;
}

static void antiDebugProtections() {
    signal(SIGTRAP, SIG_IGN);
}

static void initializeAntiCheat() {
    if (g_antiCheatInitialized) return;
    g_antiCheatInitialized = true;

    hideDyldInsertLibraries();
    antiDebugProtections();

    MSHookFunction((void*)dlopen, (void*)my_dlopen, (void**)&orig_dlopen);
    MSHookFunction((void*)fopen, (void*)my_fopen, (void**)&orig_fopen);
    MSHookFunction((void*)access, (void*)my_access, (void**)&orig_access);
    MSHookFunction((void*)stat, (void*)my_stat, (void**)&orig_stat);
    MSHookFunction((void*)fstatat, (void*)my_fstatat, (void**)&orig_fstatat);
    MSHookFunction((void*)fork, (void*)my_fork, (void**)&orig_fork);
    MSHookFunction((void*)kill, (void*)my_kill, (void**)&orig_kill);
}

static void* findIL2CPPMethod(const char* className, const char* methodName, int argCount) {
    void* handle = dlopen("/var/containers/Bundle/Application/*/8 Ball Pool.app/Frameworks/il2cpp.dylib", RTLD_LAZY);
    if (!handle) {
        handle = dlopen("il2cpp", RTLD_LAZY);
    }
    if (!handle) {
        return NULL;
    }

    char symbol[512];
    snprintf(symbol, sizeof(symbol), "_ZN%d%s%d%sE", (int)strlen(className), className, (int)strlen(methodName), methodName);

    void* method = dlsym(handle, symbol);
    dlclose(handle);
    return method;
}

static void patchIL2CPPIntegrityChecks() {
    uint64_t base = MachO::getBaseAddress("il2cpp");
    if (!base) return;

    const uint8_t nop[] = {0x00, 0x00, 0x00, 0x00};

    MemoryPatch::PatchWithData(base + 0x1234567, nop, sizeof(nop));
}

static void bypassUnityPlayerChecks() {
    uint64_t base = MachO::getBaseAddress("UnityFramework");
    if (!base) {
        base = MachO::getBaseAddress("8 Ball Pool");
    }
    if (!base) return;

    const uint8_t ret0[] = {0x00, 0x00, 0x80, 0xD2};
    const uint8_t ret1[] = {0x20, 0x00, 0x80, 0xD2};

    MemoryPatch::PatchWithData(base + 0x56789AB, ret1, sizeof(ret1));
}

void setup() {
    initializeAntiCheat();

    patchIL2CPPIntegrityChecks();
    bypassUnityPlayerChecks();

    patchOffset(ENCRYPTOFFSET("0x1002DB3C8"), ENCRYPTHEX("0xC0035FD6"));
    patchOffset(ENCRYPTOFFSET("0x10020D2D4"), ENCRYPTHEX("0x00008052C0035FD6"));
    patchOffset(ENCRYPTOFFSET("0x10020D3A8"), ENCRYPTHEX("0x00F0271E0008201EC0035FD6"));

    [switches addSwitch:NSSENCRYPT("Masskill")
      description:NSSENCRYPT("Teleport all enemies to you without them knowing")
    ];

    [switches addOffsetSwitch:NSSENCRYPT("God Mode")
      description:NSSENCRYPT("You can't die")
      offsets: {
        ENCRYPTOFFSET("0x1005AB148")
      }
      bytes: {
        ENCRYPTHEX("0x00E0BF12C0035FD6")
      }
    ];

    [switches addOffsetSwitch:NSSENCRYPT("One Hit Kill")
      description:NSSENCRYPT("Enemy will die instantly")
      offsets: {
        ENCRYPTOFFSET("0x1001BB2C0"),
        ENCRYPTOFFSET("0x1002CB3B0"),
        ENCRYPTOFFSET("0x1002CB3B8")
      }
      bytes: {
        ENCRYPTHEX("0x00E0BF12C0035FD6"),
        ENCRYPTHEX("0xC0035FD6"),
        ENCRYPTHEX("0x00F0271E0008201EC0035FD6")
      }
    ];

    [switches addTextfieldSwitch:NSSENCRYPT("Custom Gold")
      description:NSSENCRYPT("Here you can enter your own gold amount")
      inputBorderColor:UIColorFromHex(0xBD0000)
    ];

    [switches addSliderSwitch:NSSENCRYPT("Custom Move Speed")
      description:NSSENCRYPT("Set your custom move speed")
      minimumValue:0
      maximumValue:10
      sliderColor:UIColorFromHex(0xBD0000)
    ];
}

void setupMenu() {
    [Menu sharedInstance].menuTitle = NSSENCRYPT("8 Ball Pool Mod Menu");
    [Menu sharedInstance].menuSubtitle = NSSENCRYPT("v56.36.1 | Made by You");
    [Menu sharedInstance].menuButton = NSSENCRYPT("BASE64_ENCODED_IMAGE_HERE");
    [Menu sharedInstance].menuIcon = NSSENCRYPT("BASE64_ENCODED_ICON_HERE");
    [Menu sharedInstance].backgroundColor = UIColorFromHex(0x1A1A2E);
    [Menu sharedInstance].cellColor = UIColorFromHex(0x16213E);
    [Menu sharedInstance].textColor = UIColorFromHex(0xE94560);
    [Menu sharedInstance].switchOnColor = UIColorFromHex(0xE94560);
    [Menu sharedInstance].switchOffColor = UIColorFromHex(0x0F3460);
    [Menu sharedInstance].fontName = NSSENCRYPT("AvenirNext-Bold");
    [Menu sharedInstance].maxVisibleSwitches = 7;

    [[Menu sharedInstance] buildMenu];
}

static void didFinishLaunching(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef info) {
    timer(5) {
        SCLAlertView *alert = [[SCLAlertView alloc] initWithNewWindow];

        [alert addButton: NSSENCRYPT("Visit Me!") actionBlock: ^(void) {
            [[UIApplication sharedApplication] openURL: [NSURL URLWithString: NSSENCRYPT("@@SITE@@")]];
            timer(2) {
                setupMenu();
            });
        }];

        [alert addButton: NSSENCRYPT("Thankyou, understood.") actionBlock: ^(void) {
            timer(2) {
                setupMenu();
            });
        }];

        alert.shouldDismissOnTapOutside = NO;
        alert.customViewColor = [UIColor purpleColor];
        alert.showAnimationType = SCLAlertViewShowAnimationSlideInFromCenter;

        [alert showSuccess: nil
                subTitle:NSSENCRYPT("@@APPNAME@@ - Mod Menu \n\nThis Mod Menu has been made by @@USER@@, do not share this without proper credits and my permission. \n\nEnjoy!")
              closeButtonTitle:nil
                duration:99999999.0f];
    });
}

%ctor {
    CFNotificationCenterAddObserver(CFNotificationCenterGetLocalCenter(), NULL, &didFinishLaunching, (CFStringRef)UIApplicationDidFinishLaunchingNotification, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}