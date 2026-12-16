//
//  AppDelegate.m
//  cmd-eikana-helper
//
//  Created by 岩田将成 on 2016/10/01.
//  Copyright © 2016年 eikana. All rights reserved.
//

#import "AppDelegate.h"

@interface AppDelegate ()

@property (weak) IBOutlet NSWindow *window;
@end

@implementation AppDelegate

- (void)applicationDidFinishLaunching:(NSNotification *)aNotification
{
    NSString *bundleID = @"net.cmd-eikana";
    if ([NSRunningApplication runningApplicationsWithBundleIdentifier:bundleID].count == 0) {
        NSURL *applicationURL = [NSURL URLWithString:[bundleID stringByAppendingString:@"://"]];
        [[NSWorkspace sharedWorkspace] openURL:applicationURL];
    }
    [NSApp terminate:nil];
}

@end
