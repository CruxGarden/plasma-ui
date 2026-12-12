#import <AppKit/AppKit.h>
bool plasmaReducedMotion() {
  return [[NSWorkspace sharedWorkspace] accessibilityDisplayShouldReduceMotion];
}
