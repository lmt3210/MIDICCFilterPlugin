// 
// MIDICCFilter.h 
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

#include <CoreMIDI/CoreMIDI.h>
#include "AUMIDIEffectBase.h"
#include "LockFreeFIFO.h"

#include "Shared.h"
#include "LTMidi.h"

#define LT_NO_COCOA
#include "LTLog.h"

#define kMIDICCFilterVersion 0x010002
#define kMIDIPacketListSize 2048

// Parameters
const Float32 kMIDICCFilterDefaultParameterCC = 1.0;

// MIDI messages
typedef struct LTMIDIMessageInfoStruct
{
    UInt8 status;
    UInt8 channel;
    UInt8 data1;
    UInt8 data2;
    UInt32 startFrame;
} LTMIDIMessageInfoStruct;


class MIDICCFilter : public AUMIDIEffectBase
{
public:
    MIDICCFilter(AudioUnit inComponentInstance);
    virtual ~MIDICCFilter();
    virtual OSStatus Initialize();
    virtual void Cleanup();
    virtual OSStatus Version() { return kMIDICCFilterVersion; }
    virtual bool SupportsTail() { return false; }

    virtual OSStatus GetParameterInfo(AudioUnitScope inScope,
                                      AudioUnitParameterID inParameterID,
                                      AudioUnitParameterInfo &outParameterInfo);
    virtual OSStatus GetPropertyInfo(AudioUnitPropertyID inID,
                                     AudioUnitScope inScope,
                                     AudioUnitElement inElement,
                                     UInt32 &outDataSize,
                                     Boolean &outWritable);
    virtual OSStatus GetProperty(AudioUnitPropertyID inID,
                                 AudioUnitScope inScope,
                                 AudioUnitElement inElement,
                                 void *outData);
    virtual OSStatus SetProperty(AudioUnitPropertyID inID,
                                 AudioUnitScope inScope,
                                 AudioUnitElement inElement,
                                 const void *inData,
                                 UInt32 inDataSize);

    OSStatus HandleMidiEvent(UInt8 status, UInt8 channel, UInt8 data1, 
                             UInt8 data2, UInt32 inStartFrame);

    OSStatus Render(AudioUnitRenderActionFlags &ioActionFlags,
                    const AudioTimeStamp &inTimeStamp, UInt32 inNumberFrames);

private:
    AUMIDIOutputCallbackStruct mCallback;
    LockFreeFIFO<MIDIPacket> mOutputPacketFIFO;
    os_log_t mLog;
};
