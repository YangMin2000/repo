#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

@interface SBAppSwitcherSettings : NSObject
@property (nonatomic, assign) NSInteger switcherStyle;
@property (nonatomic, assign) NSInteger effectiveSwitcherStyle;
- (NSInteger)switcherStyle;
- (NSInteger)effectiveSwitcherStyle;
- (void)setSwitcherStyle:(NSInteger)style;
@end

@interface SBHomeGestureSettings : NSObject
- (BOOL)isHomeGestureEnabled;
@end

@interface SBAppSwitcherDomain : NSObject
+ (SBAppSwitcherSettings *)rootSettings;
@end

@interface BSPlatform : NSObject
+ (id)sharedInstance;
- (NSInteger)deviceClass;
@end

static BOOL gEnabled = YES;

// Đọc cấu hình từ NSUserDefaults nếu jinsb lưu settings theo bundle/prefix
static void loadPrefs(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    id val = [defaults objectForKey:@"NewGridSwitcherEnabled"];
    if (val != nil) {
        gEnabled = [val boolValue];
    }
}

%group NewGridSwitcher

// 1. Ép kiểu App Switcher sang dạng lưới (Grid = 2 trên iOS)
%hook SBAppSwitcherSettings

- (NSInteger)switcherStyle {
    if (!gEnabled) return %orig;
    return 2; // 0 = default, 1 = deck, 2 = grid (iPad style)
}

- (NSInteger)effectiveSwitcherStyle {
    if (!gEnabled) return %orig;
    return 2;
}

- (BOOL)shouldSimplifyForOptions:(NSInteger)options {
    if (!gEnabled) return %orig;
    return NO;
}

%end

// 2. Giữ cử chỉ vuốt Home trên iPhone có tai thỏ / Dynamic Island
%hook SBFluidSwitcherViewController

- (void)viewDidLoad {
    %orig;
    if (gEnabled) {
        NSLog(@"[NewGridSwitcher] SBFluidSwitcherViewController loaded");
    }
}

%end

// 3. Cho phép grid switcher trên iPhone (nếu iOS kiểm tra deviceClass)
%hook BSPlatform

- (NSInteger)deviceClass {
    NSInteger orig = %orig;
    if (!gEnabled) return orig;

    // Chỉ spoof sang iPad khi đang gọi từ các hàm kiểm tra layout switcher
    NSArray<NSString *> *stack = [NSThread callStackSymbols];
    for (NSString *frame in stack) {
        if ([frame containsString:@"SBAppSwitcher"] ||
            [frame containsString:@"SBFluidSwitcher"] ||
            [frame containsString:@"SwitcherStyle"]) {
            return 2; // iPad deviceClass
        }
    }
    return orig;
}

%end

%end

%ctor {
    loadPrefs();
    NSLog(@"[NewGridSwitcher] Loaded (enabled=%d)", gEnabled);
    if (gEnabled) {
        %init(NewGridSwitcher);

        // Áp dụng ngay cho rootSettings nếu đã khởi tạo
        Class domainCls = objc_getClass("SBAppSwitcherDomain");
        if (domainCls && [domainCls respondsToSelector:@selector(rootSettings)]) {
            id settings = [domainCls performSelector:@selector(rootSettings)];
            if (settings && [settings respondsToSelector:@selector(setSwitcherStyle:)]) {
                [(SBAppSwitcherSettings *)settings setSwitcherStyle:2];
                NSLog(@"[NewGridSwitcher] Forced switcherStyle = 2 on rootSettings");
            }
        }
    }
}
