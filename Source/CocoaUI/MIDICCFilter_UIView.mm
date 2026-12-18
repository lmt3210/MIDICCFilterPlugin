// 
// MIDICCFilter_UIView.mm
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

#import <CoreMIDI/CoreMIDI.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>

#import "MIDICCFilter_UIView.h"
#import "MIDICCFilter_ViewFactory.h"

// This listener responds to parameter changes and property notifications
void EventListenerDispatcher(void *inRefCon, void *inObject,
    const AudioUnitEvent *inEvent, UInt64 inHostTime, Float32 inValue)
{
    MIDICCFilter_UIView *SELF = (__bridge MIDICCFilter_UIView *)inRefCon;
    [SELF eventListener:inObject event: inEvent value: inValue];
}

@implementation MIDICCFilter_UIView

-(void)awakeFromNib
{
    mLog = os_log_create("com.larrymtaylor.au.MIDICCFilter", "View");
    
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: awakeFromNib");
#endif
    
    mAU = nil;
    mView = nil;
    
    // Setup background color
    mBackground = [NSColor colorWithSRGBRed:(61.0 / 255.0) green:(39.0 / 255.0)
                   blue:(93.0 / 255.0) alpha:1.0];
}

- (void)drawRect:(NSRect)dirtyRect
{
    [mBackground set];
    NSRectFill(dirtyRect);
 
    // Draw all other controls after filling the background
    [super drawRect:dirtyRect];
}

- (void)dealloc
{
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO, @"MIDICCFilter: dealloc");
#endif
    
    [self removeListeners];
}

// Public functions
- (void)setAU:(AudioUnit)inAU withView:(NSView *)view
{
    // Remove any previous listeners
    if (mAU)
    {
        [self removeListeners];
    }
    
    mAU = inAU;
    mView = view;
    
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: setAU, mAU = 0x%016x", mAU);
    
    mHelpWindow = nil;
    mAboutBox = nil;
    [self setupWindow];
    
    // Add new listeners for parameter changes, etc.
    [self addListeners];
}

- (void)setupWindow
{
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO, @"MIDICCFilter: setupWindow");
#endif

    [[mView window] setStyleMask:(NSWindowStyleMaskTitled)];
    [[mView window] setMinSize:NSMakeSize(kMIDICCFilterXIBWidth,
                                          kMIDICCFilterXIBHeight)];
    [[mView window] setMaxSize:NSMakeSize(kMIDICCFilterXIBWidth,
                                          kMIDICCFilterXIBHeight)];
    [[mView window] setReleasedWhenClosed:NO];
    NSButton *minimizeButton =
    [[mView window] standardWindowButton:NSWindowMiniaturizeButton];
    [minimizeButton setHidden:YES];
    NSButton *maximizeButton =
    [[mView window] standardWindowButton:NSWindowZoomButton];
    [maximizeButton setHidden:YES];
    NSButton *closeButton =
    [[mView window] standardWindowButton:NSWindowCloseButton];
    [closeButton setHidden:YES];
    NSButton *menuButton = [NSButton buttonWithTitle:@"" target:self
                            action:@selector(menuButton:)];
    [menuButton setButtonType:NSButtonTypeMomentaryPushIn];
    [menuButton setFrame:NSMakeRect(0, 0, 50, 50)];
    NSString *path = [[NSBundle bundleForClass: [MIDICCFilter_UIView class]]
                      pathForImageResource:@"ThreeLines"];
    NSImage *pattern = [[NSImage alloc] initByReferencingFile:path];
    [pattern setSize:NSMakeSize(35, 35)];
    [menuButton setImage:pattern];
    [menuButton setBordered:false];
    
    // Create the menu
    mContextMenu = [[NSMenu alloc] initWithTitle:@""];
    NSMenuItem *item1 = [[NSMenuItem alloc] initWithTitle:@"Help"
                         action:@selector(helpButton:) keyEquivalent:@""];
    NSMenuItem *item2 = [[NSMenuItem alloc] initWithTitle:@"About"
                         action:@selector(aboutButton:) keyEquivalent:@""];
    
    // Add items to the menu
    [mContextMenu addItem:item1];
    [mContextMenu addItem:[NSMenuItem separatorItem]];
    [mContextMenu addItem:item2];
    [mView addSubview:menuButton];
    
    // Create the check boxes
    NSColor *color = [NSColor whiteColor];
    NSDictionary *attributes = @{ NSForegroundColorAttributeName:color };
    mCheckBoxes = [[NSMutableArray alloc] init];
    
    for (int i = 0, x = 0, y = kMIDICCFilterXIBHeight - 30;
         i < kMIDICCNumberOfCCs; i++)
    {
        // Create one check box
        NSRect frame = NSMakeRect(25 + (x * 90), y, 100, 20);
        NSButton *myCheckBox = [[NSButton alloc] initWithFrame:frame];
        [myCheckBox setButtonType:NSButtonTypeSwitch];
        NSString *title = [NSString stringWithFormat:@"CC %02i", i];
        NSAttributedString *attrTitle = [[NSAttributedString alloc]
            initWithString:title attributes:attributes];
        [myCheckBox setAttributedTitle:attrTitle];
        [myCheckBox setTarget:self];
        [myCheckBox setTag:i];
        [myCheckBox setState:NSControlStateValueOn];
        [mCheckBoxes addObject:myCheckBox];
        [myCheckBox setAction:@selector(checkBoxClicked:)];
        
        // Add check box to the view
        [mView addSubview:myCheckBox];
        
        if (++x == 8)
        {
            x = 0;
            y -= 30;
        }
    }

    // Create select and deselect buttons
    mSelectAllButton =
        [[NSButton alloc] initWithFrame:NSMakeRect(235, 10, 130, 30)];
    [mSelectAllButton setTitle:@"Select All"];
    [mSelectAllButton setBezelColor:[NSColor colorWithSRGBRed:(61.0 / 255.0)
                                     green:(39.0 / 255.0) blue:(93.0 / 255.0)
                                     alpha:1.0]];
    [mSelectAllButton setTarget:self];
    [mSelectAllButton setAction:@selector(selectAllButtonPressed:)];
    [mView addSubview:mSelectAllButton];
    mDeselectAllButton =
        [[NSButton alloc] initWithFrame:NSMakeRect(385, 10, 130, 30)];
    [mDeselectAllButton setTitle:@"Deselect All"];
    [mDeselectAllButton setBezelColor:[NSColor colorWithSRGBRed:(61.0 / 255.0)
                                       green:(39.0 / 255.0) blue:(93.0 / 255.0)
                                       alpha:1.0]];
    [mDeselectAllButton setTarget:self];
    [mDeselectAllButton setAction:@selector(deselectAllButtonPressed:)];
    [mView addSubview:mDeselectAllButton];
    
    // Sync
    [self getParameterValues];
    [mView display];
}

- (void)selectAllButtonPressed:(id)sender
{
    for (int i = 0; i < kMIDICCNumberOfCCs; i++)
    {
        [mCheckBoxes[i] setState:NSControlStateValueOn];
    }

    [self setParameterValues];
}

- (void)deselectAllButtonPressed:(id)sender
{
    for (int i = 0; i < kMIDICCNumberOfCCs; i++)
    {
        [mCheckBoxes[i] setState:NSControlStateValueOff];
    }

    [self setParameterValues];
}

- (void)checkBoxClicked:(id)sender
{
    NSButton *checkBox = (NSButton *)sender;
    NSInteger tag = [checkBox tag];
    Float32 value = 0;

    if ([checkBox state] == NSControlStateValueOn)
    {
        value = 1.0;
    }

    OSStatus err = AudioUnitSetParameter(mAU, (AudioUnitParameterID)tag,
                                         kAudioUnitScope_Global, 0, value, 0);
 
    if (err != noErr)
    {
        LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_ERROR,
              @"MIDICCFilter: Error from AudioUnitSetParameter, "
               "error = %i", err);
    }
}

- (void)menuButton:(id)sender
{
    // Get the current event (mouse down event)
    NSEvent *event = [NSApp currentEvent];
    
    // Show the menu at the location of the button
    [NSMenu popUpContextMenu:mContextMenu withEvent:event forView:sender];
}

- (void)helpButton:(id)sender
{
    if (mHelpWindow == nil)
    {
        [self createHelpWindow];
    }
    
    [mHelpWindow center];
    [mHelpWindow makeKeyAndOrderFront:self];
}

- (void)createHelpWindow
{
    NSBundle *bundle =
    [NSBundle bundleForClass:[MIDICCFilter_UIView class]];
    NSURL *helpPath = [bundle URLForResource:@"Help" withExtension:@"html"];
    NSString *text = [NSString stringWithContentsOfURL:helpPath
                      encoding:NSASCIIStringEncoding error:nil];
    NSAttributedString *helpText =
        [[NSAttributedString alloc]
         initWithData:[text dataUsingEncoding:NSUnicodeStringEncoding]
         options:@{NSDocumentTypeDocumentAttribute:NSHTMLTextDocumentType}
         documentAttributes:nil error:nil];
    
    NSRect windowFrame = NSMakeRect(200, 200, 400, 400);  // x, y, w, h
    mHelpWindow = [[NSWindow alloc] initWithContentRect:windowFrame
                   styleMask:(NSWindowStyleMaskTitled |
                   NSWindowStyleMaskResizable |
                   NSWindowStyleMaskClosable)
                   backing:NSBackingStoreBuffered defer:NO];
    
    [mHelpWindow setMinSize:NSMakeSize(400, 200)];  // w, h
    [mHelpWindow setMaxSize:NSMakeSize(FLT_MAX, FLT_MAX)];
    [mHelpWindow setReleasedWhenClosed:NO];
    
    NSRect textFrame = NSMakeRect(200, 200, 380, 600);
    NSTextView *mTextView = [[NSTextView alloc] initWithFrame:textFrame];
    
    NSScrollView *mScrollView =
        [[NSScrollView alloc] initWithFrame:[[mHelpWindow contentView] frame]];
    NSSize contentSize = [mScrollView contentSize];
    
    [mScrollView setBorderType:NSNoBorder];
    [mScrollView setHasVerticalScroller:YES];
    [mScrollView setHasHorizontalScroller:NO];
    [mScrollView setAutoresizingMask:NSViewHeightSizable];
    
    [mTextView setMinSize:NSMakeSize(0.0, contentSize.height)];
    [mTextView setMaxSize:NSMakeSize(FLT_MAX, FLT_MAX)];
    [mTextView setVerticallyResizable:YES];
    [mTextView setHorizontallyResizable:NO];
    [mTextView setAutoresizingMask:NSViewHeightSizable];
    [mTextView setEditable:NO];
    
    [[mTextView textContainer]
     setContainerSize:NSMakeSize(contentSize.width - 10, FLT_MAX)];
    [[mTextView textContainer] setWidthTracksTextView:YES];
    [mTextView setBackgroundColor:[NSColor colorWithSRGBRed:(61.0 / 255.0)
                                   green:(39.0 / 255.0) blue:(93.0 / 255.0)
                                   alpha:1.0]];
    
    [mScrollView setDocumentView:mTextView];
    [mHelpWindow setContentView:mScrollView];
    
    [mTextView setTextColor:[NSColor whiteColor]];
    [[mTextView textStorage] setAttributedString:helpText];
}

- (void)aboutButton:(id)sender
{
    if (mAboutBox == nil)
    {
        [self createAboutBox];
    }
    
    [mAboutBox center];
    [mAboutBox makeKeyAndOrderFront:self];
}

- (void)createAboutBox
{
    NSBundle *bundle =
        [NSBundle bundleForClass:[MIDICCFilter_UIView class]];
    NSURL *creditsPath = [bundle URLForResource:@"Credits"
                          withExtension:@"html"];
    NSString *text = [NSString stringWithContentsOfURL:creditsPath
                      encoding:NSASCIIStringEncoding error:nil];
    NSAttributedString *aboutText =
        [[NSAttributedString alloc]
         initWithData:[text dataUsingEncoding:NSUnicodeStringEncoding]
         options:@{NSDocumentTypeDocumentAttribute:NSHTMLTextDocumentType}
         documentAttributes:nil error:nil];
    
    mAboutBox = [[NSWindow alloc]
                 initWithContentRect:NSMakeRect(0, 0, 350, 200)
                 styleMask:(NSWindowStyleMaskClosable |
                            NSWindowStyleMaskTitled)
                 backing:NSBackingStoreBuffered defer:NO];
    [mAboutBox setReleasedWhenClosed:NO];
    [mAboutBox setBackgroundColor:[NSColor colorWithSRGBRed:(61.0 / 255.0)
                                   green:(39.0 / 255.0) blue:(93.0 / 255.0)
                                   alpha:1.0]];
    
    NSView *contentView = [[NSView alloc] initWithFrame:[mAboutBox frame]];
    [mAboutBox setContentView:contentView];
    
    NSTextField *about =
        [[NSTextField alloc] initWithFrame:[contentView frame]];
    [about setEditable:NO];
    [about setBezeled:NO];
    [about setDrawsBackground:NO];
    
    // Both of these are needed, otherwise hyperlink won't accept mousedown
    [about setAllowsEditingTextAttributes: YES];
    [about setSelectable: YES];
    [about setAttributedStringValue:aboutText];
    [contentView addSubview:about];
}

- (void)addListeners
{
    if (mAU)
    {
        OSStatus err =
            AUEventListenerCreate(EventListenerDispatcher,
                                  (void *)CFBridgingRetain(self),
                                  CFRunLoopGetCurrent(),
                                  kCFRunLoopDefaultMode, 0.05, 0.05,
                                  &mAUEventListener);

        if (err != noErr)
        {
            LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_ERROR,
                  @"MIDICCFilter: Error from AUEventListenerCreate, "
                   "error = %i", err);
        }

        // Add listeners for parameter changes
        AudioUnitEvent auEvent;
        
        for (int i = 0; i < kMIDICCNumberOfCCs; i++)
        {
            auEvent.mArgument.mParameter.mAudioUnit = mAU;
            auEvent.mArgument.mParameter.mParameterID = i;
            auEvent.mArgument.mParameter.mScope = kAudioUnitScope_Global;
            auEvent.mArgument.mParameter.mElement = 0;
            
            auEvent.mEventType = kAudioUnitEvent_ParameterValueChange;
            err = AUEventListenerAddEventType(mAUEventListener,
                                              (void *)CFBridgingRetain(self),
                                              &auEvent);
 
            if (err != noErr)
            {
                LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_ERROR,
                      @"MIDICCFilter: Error from AUEventListenerAddEventType, "
                      "error = %i", err);
            }
        }
        
        // Add a listener for the changes in our custom property
        // The Audio unit will send a property change when the unit
        // is initialized
        auEvent.mEventType = kAudioUnitEvent_PropertyChange;
        auEvent.mArgument.mProperty.mAudioUnit = mAU;
        auEvent.mArgument.mProperty.mPropertyID =
            kAudioUnitCustomPropertyInit;
        auEvent.mArgument.mProperty.mScope = kAudioUnitScope_Global;
        auEvent.mArgument.mProperty.mElement = 0;
        err = AUEventListenerAddEventType(mAUEventListener,
                                          (void *)CFBridgingRetain(self),
                                          &auEvent);
 
        if (err != noErr)
        {
            LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_ERROR,
                  @"MIDICCFilter: Error from AUEventListenerAddEventType, "
                   "error = %i", err);
        }
    }
}

- (void)removeListeners
{
    if (mAUEventListener)
    {
        AUListenerDispose(mAUEventListener);
    }

    mAUEventListener = NULL;
}

- (void)getParameterValues
{
    for (int i = 0; i < kMIDICCNumberOfCCs; i++)
    {
        Float32 value;
        OSStatus err = AudioUnitGetParameter(mAU, (AudioUnitParameterID)i,
                                             kAudioUnitScope_Global,
                                             0, &value);
        
        if (err != noErr)
        {
            LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_ERROR,
                  @"MIDICCFilter: Error from AudioUnitGetParameter, "
                   "error = %i", err);
            break;
        }

        if (value == 1.0)
        {
            [mCheckBoxes[i] setState:NSControlStateValueOn];
        }
        else
        {
            [mCheckBoxes[i] setState:NSControlStateValueOff];
        }
    }
}

- (void)setParameterValues
{
    for (int i = 0; i < kMIDICCNumberOfCCs; i++)
    {
        Float32 value;

        if ([mCheckBoxes[i] state] == NSControlStateValueOn)
        {
            value = 1.0;
        }
        else
        {
            value = 0;
        }

        OSStatus err = AudioUnitSetParameter(mAU, (AudioUnitParameterID)i,
                                             kAudioUnitScope_Global, 0,
                                             value, 0);
 
        if (err != noErr)
        {
            LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_ERROR,
                  @"MIDICCFilter: Error from AudioUnitSetParameter, "
                   "error = %i", err);
            break;
        }
    }
}

- (void)eventListener:(void *)inObject
    event:(const AudioUnitEvent *)inEvent value:(Float32)inValue
{
    switch (inEvent->mEventType)
    {
        case kAudioUnitEvent_PropertyChange:
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: eventListener kAudioUnitEvent_PropertyChange");
#endif
            if (inEvent->mArgument.mProperty.mPropertyID ==
                kAudioUnitCustomPropertyInit)
            {
                [self getParameterValues];
            }
            break;
        case kAUParameterListener_AnyParameter:
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: eventListener kAUParameterListener_AnyParameter");
#endif
            break;
        case kAudioUnitEvent_ParameterValueChange:
            [self getParameterValues];
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: eventListener "
           "kAUParameterListener_ParameterValueChange");
#endif
            break;
        case kAudioUnitEvent_BeginParameterChangeGesture:
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: eventListener "
           "kAudioUnitEvent_BeginParameterChangeGesture");
#endif
            break;
        case kAudioUnitEvent_EndParameterChangeGesture:
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: eventListener "
           "kAudioUnitEvent_EndParameterChangeGesture");
#endif
            break;
        default:
#ifdef LT_AU_DEBUG
    LTLog(mLog, LTLOG_NO_FILE, OS_LOG_TYPE_INFO,
          @"MIDICCFilter: eventListener default");
#endif
            break;
    }
}

@end
