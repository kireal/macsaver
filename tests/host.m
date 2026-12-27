#import <ScreenSaver/ScreenSaver.h>
#import <QuartzCore/CAMetalLayer.h>
#import <Metal/Metal.h>

// Exercise the actual, signed loadable bundle without changing the active saver.
static void settle(void) {
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        [NSApplication sharedApplication];
        NSCAssert(argc == 2, @"Specify the path to MacSaver.saver");
        NSBundle *bundle = [NSBundle bundleWithPath:[NSString stringWithUTF8String:argv[1]]];
        NSError *error = nil;
        BOOL loaded = [bundle loadAndReturnError:&error];
        NSCAssert(loaded, @"Bundle failed to load: %@", error);
        Class cls = bundle.principalClass;
        NSCAssert([cls isSubclassOfClass:ScreenSaverView.class], @"Invalid principal class");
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
            [view stopAnimation];
            [host close];
        }
        puts("PASS: saver load, playback, preview, options, resize, stop and restart");
    }
    return 0;
}
