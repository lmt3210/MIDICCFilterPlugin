// 
// MIDICCFilter_UIView.h 
//
// Copyright (c) 2026 Larry M. Taylor
//
// This software is provided 'as-is', without any express or implied
// warranty. In no event will the authors be held liable for any damages
// arising from the use of this software. Permission is granted to anyone to
// use this software for any purpose, including commercial applications, and
// to alter it and redistribute it freely, subject to 
// the following restrictions:
//
// 1. The origin of this software must not be misrepresented; you must not
//    claim that you wrote the original software. If you use this software
//    in a product, an acknowledgment in the product documentation would be
//    appreciated but is not required.
// 2. Altered source versions must be plainly marked as such, and must not be
//    misrepresented as being the original software.
// 3. This notice may not be removed or altered from any source
//    distribution.
//

#import <Cocoa/Cocoa.h>
#import <AudioUnit/AudioUnit.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AudioToolbox/AudioUnitUtilities.h>

#import "Shared.h"
#import "LTLog.h"

const Float32 kMIDICCFilterXIBWidth = 750.0;
const Float32 kMIDICCFilterXIBHeight = 530.0;

// Note: It is important to rename ALL UI classes when using
// the XCode Audio Unit with Cocoa View template.
// Cocoa has a flat namespace, and if you use the default 
// filenames, it is possible that you will
// get a namespace collision with classes from the 
// cocoa view of a previously loaded audio unit.
// We recommend that you use a unique prefix that 
// includes the manufacturer name and unit name on
// all objective-C source files. You may use an 
// underscore in your name, but please refrain from
// starting your class name with an underscore as these 
// names are reserved for Apple.

@interface MIDICCFilter_UIView : NSView
{
    // Main window
    NSView *mView;
    NSColor *mBackground;
    
    // Event listener
    AUEventListenerRef mAUEventListener;

    // Menus
    NSMenu *mContextMenu;
    
    // Buttons
    NSMutableArray *mCheckBoxes;
    NSButton *mSelectAllButton;
    NSButton *mDeselectAllButton;
    
    // Other windows
    NSWindow *mHelpWindow;
    NSWindow *mAboutBox;
    
    // Other members
    AudioUnit mAU;
    
    // Logging
    os_log_t mLog;
}

@property (strong) NSMutableArray *mEvents;

// Public functions
- (void)setAU:(AudioUnit)inAU withView:(NSView *)view;
- (void)eventListener:(void *) inObject
    event:(const AudioUnitEvent *)inEvent value:(Float32)inValue;

@end
