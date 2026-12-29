#import <ScreenSaver/ScreenSaver.h>
#import <QuartzCore/CAMetalLayer.h>
#import <Metal/Metal.h>

// Exercise the actual, signed loadable bundle without changing the active saver.
static void settle(void) {
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
}

// Optional integration check. Listen for a real dismissal without broadcasting
// synthetic system events or installing the bundle. No windows need to render.
static int watchDismissal(Class cls) {
    NSRect rect = NSMakeRect(0, 0, 160, 90);
    ScreenSaverView *playback = [[cls alloc] initWithFrame:rect isPreview:NO];
    ScreenSaverView *preview = [[cls alloc] initWithFrame:rect isPreview:YES];
    [playback startAnimation];
    [preview startAnimation];
    NSCAssert(playback.isAnimating && preview.isAnimating, @"Missing animation timer");
    puts("Start and dismiss the system screen saver within 90 seconds.");
    fflush(stdout);
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:90];
    while (playback.isAnimating && deadline.timeIntervalSinceNow > 0) settle();
    BOOL stopped = !playback.isAnimating && !playback.subviews.count && preview.isAnimating;
    [playback stopAnimation];
    [preview stopAnimation];
    puts(stopped ? "PASS: dismissal stopped playback only" : "FAIL: dismissal missed or preview stopped");
    return stopped ? 0 : 1;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        BOOL watch = argc == 3 && !strcmp(argv[2], "--watch-dismissal");
        NSCAssert(argc == 2 || watch, @"Specify the path to MacSaver.saver and optional --watch-dismissal");
        NSBundle *bundle = [NSBundle bundleWithPath:[NSString stringWithUTF8String:argv[1]]];
        NSError *error = nil;
        BOOL loaded = [bundle loadAndReturnError:&error];
        NSCAssert(loaded, @"Bundle failed to load: %@", error);
        Class cls = bundle.principalClass;
        NSCAssert([cls isSubclassOfClass:ScreenSaverView.class], @"Invalid principal class");
        if (watch) return watchDismissal(cls);
        for (int preview = 0; preview <= 1; preview++) {
            NSRect rect = NSMakeRect(0, 0, 320, 180);
            NSWindow *host = [[NSWindow alloc] initWithContentRect:rect styleMask:NSWindowStyleMaskBorderless
                                                           backing:NSBackingStoreBuffered defer:NO];
            host.releasedWhenClosed = NO;
            [host setFrameOrigin:NSMakePoint(-20000, -20000)];
            ScreenSaverView *view = [[cls alloc] initWithFrame:rect isPreview:preview];
            NSCAssert(view && view.isPreview == preview, @"Invalid preview flag");
            host.contentView = view;
            [host orderBack:nil];
            [view startAnimation];
            settle();
            NSCAssert(view.isAnimating, @"No animation timer");
            if (preview) {
                NSCAssert(view.animationTimeInterval >= 1.0 / 15.0, @"Preview should be capped");
                NSCAssert(view.hasConfigureSheet && view.configureSheet.contentView, @"Missing options");
            }
            NSView *surface = view.subviews.firstObject;
            NSCAssert([surface.layer isKindOfClass:CAMetalLayer.class], @"No Metal layer");
            CAMetalLayer *layer = (CAMetalLayer *)surface.layer;
            NSCAssert(layer.device && layer.drawableSize.width > 0, @"No Metal device or target");
            CGSize original = layer.drawableSize;
            [host setContentSize:NSMakeSize(192, 320)];
            settle();
            NSCAssert(layer.drawableSize.width < original.width && layer.drawableSize.height > original.height,
                      @"Surface did not resize");
            [view stopAnimation];
            NSCAssert(!view.isAnimating && view.subviews.count == 0, @"Did not clean up");
            [view startAnimation];
            settle();
            NSCAssert(view.isAnimating && view.subviews.count == 1, @"Restart failed");

            // The system host can hide or detach the view without stopping it.
            [host orderOut:nil];
            settle();
            if (preview) {
                NSCAssert(view.isAnimating, @"Hiding the preview must allow it to return");
            } else {
                NSCAssert(!view.isAnimating && !view.subviews.count, @"Hidden saver still active");
                [view animateOneFrame];
                NSCAssert(!view.subviews.count, @"Late frame revived a dismissed saver");
                // A remote host can start the next session before ordering in.
                [view startAnimation];
                settle();
                NSCAssert(view.isAnimating, @"Offscreen start was mistaken for dismissal");
            }
            [host orderBack:nil];
            [view startAnimation];
            settle();
            NSCAssert(view.isAnimating && view.subviews.count == 1, @"Duplicate timer or surface");
            host.contentView = nil;
            NSCAssert(!view.isAnimating && !view.subviews.count, @"Detached saver still active");
            // An explicit stop after the fallback is harmless.
            [view stopAnimation];
            [host close];
        }
        puts("PASS: saver load, playback, preview, options, resize, dismissal, detach and restart");
    }
    return 0;
}
