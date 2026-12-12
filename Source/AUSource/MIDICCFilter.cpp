// 
// MIDICCFilter.cpp 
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

#include "MIDICCFilter.h"

// #define LT_AU_DEBUG


AUDIOCOMPONENT_ENTRY(AUMIDIEffectFactory, MIDICCFilter)

MIDICCFilter::MIDICCFilter(AudioUnit inComponentInstance) :
    AUMIDIEffectBase(inComponentInstance),
    mOutputPacketFIFO(LockFreeFIFO<MIDIPacket>(32))
{
    mLog = os_log_create("com.larrymtaylor.au.MIDICCFilter", "AU");

#ifdef LT_AU_DEBUG
    os_log_with_type(mLog, OS_LOG_TYPE_INFO, "MIDICCFilter::MIDICCFilter");
#endif

    CreateElements();
        
    mCallback.midiOutputCallback = nullptr;
        
    // All the parameters must be set to their initial values here
    // These calls have the effect both of defining the parameters
    // for the first time and assigning their initial values
    for (int i = 0; i < kMIDICCNumberOfCCs; i++)
    {
        SetParameter(i, kAudioUnitScope_Global, 0,
                     kMIDICCFilterDefaultParameterCC, 0);
    }
}

MIDICCFilter::~MIDICCFilter()
{
#ifdef LT_AU_DEBUG
    os_log_with_type(mLog, OS_LOG_TYPE_INFO, "MIDICCFilter::~MIDICCFilter");
#endif
}

void MIDICCFilter::Cleanup()
{
#ifdef LT_AU_DEBUG
    os_log_with_type(mLog, OS_LOG_TYPE_INFO, "MIDICCFilter::Cleanup");
#endif
}

OSStatus MIDICCFilter::Initialize()
{ 
#ifdef LT_AU_DEBUG
    os_log_with_type(mLog, OS_LOG_TYPE_INFO, "MIDICCFilter::Initialize");
#endif

    OSStatus result = AUMIDIEffectBase::Initialize();

    if (result == noErr)
    {
        // In case the AU was un-initialized and parameters were changed,
        // the view can now be made aware it needs to update
        PropertyChanged(kAudioUnitCustomPropertyInit,
                        kAudioUnitScope_Global, 0);
#ifdef LT_AU_DEBUG
        os_log_with_type(mLog, OS_LOG_TYPE_INFO,
                         "MIDICCFilter::Initialize sent PropertyChanged for "
                         "kAudioUnitCustomPropertyInit");
#endif
    }
#ifdef LT_AU_DEBUG
    else
    {
        char str1[LT_AU_MESSAGE_LENGTH] = { 0 };
        statusToString(result, str1);
        os_log_with_type(mLog, OS_LOG_TYPE_INFO,
                         "MIDICCFilter: AUMIDIEffectBase::"
                         "Initialize returned %{public}s", str1);
    }
#endif

    return result;
}

OSStatus MIDICCFilter::GetParameterInfo(AudioUnitScope inScope,
    AudioUnitParameterID inParameterID,
    AudioUnitParameterInfo &outParameterInfo)
{
    OSStatus status = kAudioUnitErr_InvalidParameter;
    
    if (inScope == kAudioUnitScope_Global)
    {
        outParameterInfo.flags = kAudioUnitParameterFlag_IsWritable |
                                 kAudioUnitParameterFlag_IsReadable;
        
        if ((inParameterID >= 0) && (inParameterID < kMIDICCNumberOfCCs))
        {
                AUBase::FillInParameterName
                    (outParameterInfo, CFStringCreateWithFormat(NULL, NULL,
                    CFSTR("cc%i"), inParameterID), false);
                outParameterInfo.unit = kAudioUnitParameterUnit_Boolean;
                outParameterInfo.minValue = 0.0;
                outParameterInfo.maxValue = 1.0;
                outParameterInfo.defaultValue =
                    kMIDICCFilterDefaultParameterCC;
                status = noErr;
        }
    }
    else
    {
        status = kAudioUnitErr_InvalidScope;

#ifdef LT_AU_DEBUG
        char str1[LT_AU_MESSAGE_LENGTH] = { 0 };
        statusToString(status, str1);
        int id = (unsigned int)inParameterID;
        os_log_with_type(mLog, OS_LOG_TYPE_INFO,
                         "MIDICCFilter::GetParameterInfo ID = %{public}i, "
                         "returning %{public}s", id, str1);
#endif
    }
    
    return status;
}

OSStatus MIDICCFilter::GetPropertyInfo(AudioUnitPropertyID inID,
                                       AudioUnitScope inScope,
                                       AudioUnitElement inElement,
                                       UInt32 &outDataSize,
                                       Boolean &outWritable)
{
    OSStatus status = kAudioUnitErr_InvalidProperty;

    if (inScope == kAudioUnitScope_Global)
    {
        switch (inID)
        {
            case kAudioUnitProperty_CocoaUI:
                outWritable = false;
                outDataSize = sizeof(AudioUnitCocoaViewInfo);
                status =  noErr;
                break;
            case kAudioUnitProperty_MIDIOutputCallbackInfo:
                outDataSize = sizeof(CFArrayRef);
                outWritable = false;
                status = noErr;
                break;
            case kAudioUnitProperty_MIDIOutputCallback:
                outDataSize = sizeof(AUMIDIOutputCallbackStruct);
                outWritable = true;
                status = noErr;
                break;
            default:
                status = kAudioUnitErr_InvalidProperty;
                break;
        }
    }
    else
    {
        status = kAudioUnitErr_InvalidScope;
    }

#ifdef LT_AU_DEBUG
    char str1[LT_AU_MESSAGE_LENGTH] = { 0 };
    char str2[LT_AU_MESSAGE_LENGTH] = { 0 };
    propertyIDToString(inID, str1);
    statusToString(status, str2);
    os_log_with_type(mLog, OS_LOG_TYPE_INFO,
                     "MIDICCFilter::GetPropertyInfo ID = %{public}s, "
                     "returning %{public}s", str1, str2);
#endif

    return status;
}

OSStatus MIDICCFilter::GetProperty(AudioUnitPropertyID inID,
                                   AudioUnitScope inScope,
                                   AudioUnitElement inElement,
                                   void *outData)
{
    OSStatus status = kAudioUnitErr_InvalidProperty;

    if (inScope == kAudioUnitScope_Global) 
    {
        if (inID == kAudioUnitProperty_MIDIOutputCallbackInfo)
        {
            CFStringRef strs[1];
            strs[0] = CFSTR("MIDI Callback");
            CFArrayRef callbackArray =
                CFArrayCreate(NULL, (const void **)strs, 1,
                              &kCFTypeArrayCallBacks);
            *(CFArrayRef *)outData = callbackArray;
            status = noErr;
        }
        else if (inID == kAudioUnitProperty_CocoaUI)
        {
            // Look for a resource in the main bundle by name and type.
            CFBundleRef bundle =
                CFBundleGetBundleWithIdentifier
                    (CFSTR("com.larrymtaylor.au.MIDICCFilter"));
        
            if (bundle == NULL)
            {
                os_log_with_type(mLog, OS_LOG_TYPE_ERROR,
                                 "MIDICCFilter bundle == NULL");
                return -1;
            }
        
            CFURLRef bundleURL =
                CFBundleCopyResourceURL(bundle, CFSTR("MIDICCFilterView"),
                                        CFSTR("bundle"), NULL);

            if (bundleURL == NULL)
            {
                os_log_with_type(mLog, OS_LOG_TYPE_ERROR,
                                 "MIDICCFilter bundleURL == NULL");
                return -1;
            }

            // Name of the main class that implements
            // the AUCocoaUIBase protocol
            CFStringRef className = CFSTR("MIDICCFilter_ViewFactory");
            AudioUnitCocoaViewInfo cocoaInfo = { bundleURL, { className } };
            *((AudioUnitCocoaViewInfo *)outData) = cocoaInfo;
            status = noErr;
        }
    }
    else
    {
        status = kAudioUnitErr_InvalidScope;
    }

#ifdef LT_AU_DEBUG
    char str1[LT_AU_MESSAGE_LENGTH] = { 0 };
    char str2[LT_AU_MESSAGE_LENGTH] = { 0 };
    propertyIDToString(inID, str1);
    statusToString(status, str2);
    os_log_with_type(mLog, OS_LOG_TYPE_INFO,
                     "MIDICCFilter::GetProperty ID = %{public}s, "
                     "returning %{public}s", str1, str2);
#endif

    return status;
}

OSStatus MIDICCFilter::SetProperty(AudioUnitPropertyID inID,
                                   AudioUnitScope inScope,
                                   AudioUnitElement inElement,
                                   const void *inData,
                                   UInt32 inDataSize)
{
    OSStatus status = kAudioUnitErr_InvalidProperty;

    if (inScope == kAudioUnitScope_Global)
    {
        if (inID == kAudioUnitProperty_MIDIOutputCallback)
        {
            if (inDataSize < sizeof(AUMIDIOutputCallbackStruct))
            {
                status = kAudioUnitErr_InvalidPropertyValue;
            }
            else
            {
                mCallback = *((AUMIDIOutputCallbackStruct *)inData);
                status = noErr;
            }
        }
    }
    else
    {
        status = kAudioUnitErr_InvalidScope;
    }

#ifdef LT_AU_DEBUG
    char str1[LT_AU_MESSAGE_LENGTH] = { 0 };
    char str2[LT_AU_MESSAGE_LENGTH] = { 0 };
    propertyIDToString(inID, str1);
    statusToString(status, str2);
    os_log_with_type(mLog, OS_LOG_TYPE_INFO,
                     "MIDICCFilter::SetProperty ID = %{public}s, "
                     "returning %{public}s", str1, str2);
#endif

    return status;
}

OSStatus MIDICCFilter::HandleMidiEvent(UInt8 status, UInt8 channel,
                                       UInt8 data1, UInt8 data2,
                                       UInt32 inStartFrame) 
{
    if (!IsInitialized())
    {
        os_log_with_type(mLog, OS_LOG_TYPE_ERROR,
                         "MIDICCFilter::HandleMidiEvent returned "
                         "kAudioUnitErr_Uninitialized");
        
        return kAudioUnitErr_Uninitialized;
    }
  
    bool savePacket = false;
    
    if (status != MIDI_CONTROL_CHANGE)
    {
        savePacket = true;
    }
    else  // status == MIDI_CONTROL_CHANGE
    {
        AudioUnitParameterValue value;
        GetParameter((AudioUnitParameterID)data1, kAudioUnitScope_Global, 0,
                     value);

        if (value == 1.0)
        {
            savePacket = true;
        }
    }

    if (savePacket == true)
    {
        MIDIPacket *packet = mOutputPacketFIFO.WriteItem();
        mOutputPacketFIFO.AdvanceWritePtr();
        
        if (packet == NULL)
        {
            os_log_with_type(mLog, OS_LOG_TYPE_ERROR,
                             "MIDICCFilter::HandleMidiEvent returned "
                             "kAudioUnitErr_FailedInitialization");
            
            return kAudioUnitErr_FailedInitialization;
        }

        memset(packet->data, 0, sizeof(Byte) * 256);
        ((status == 0xC0) || (status == 0xD0)) ? packet->length = 2 :
            packet->length = 3;
        packet->data[0] = status | channel;
        packet->data[1] = data1;
        packet->data[2] = data2;
        packet->timeStamp = (MIDITimeStamp)inStartFrame;
    }

    return noErr;
}

OSStatus MIDICCFilter::Render(AudioUnitRenderActionFlags &ioActionFlags,
                              const AudioTimeStamp &inTimeStamp,
                              UInt32 inNumberFrames) 
{
    // Zero the audio buffers
    AUOutputElement *outputBus = GetOutput(0);
    outputBus->PrepareBuffer(inNumberFrames);
    AudioBufferList& outputBufList = outputBus->GetBufferList();
    AUBufferList::ZeroBuffer(outputBufList);

    // Process the MIDI data
    Byte listBuffer[kMIDIPacketListSize];
    MIDIPacketList *packetList = (MIDIPacketList*)listBuffer;
    MIDIPacket *packetListIterator = MIDIPacketListInit(packetList);
  
    MIDIPacket *packet = mOutputPacketFIFO.ReadItem();
    
    while (packet != NULL)
    {
        // This is where the MIDI packets get processed
        if (packetListIterator == NULL)
        {
            return noErr;
        }

        packet->timeStamp = inTimeStamp.mHostTime;
        packetListIterator =
            MIDIPacketListAdd(packetList, kMIDIPacketListSize,
                              packetListIterator, packet->timeStamp,
                              packet->length, packet->data);
        mOutputPacketFIFO.AdvanceReadPtr();
        packet = mOutputPacketFIFO.ReadItem();
    }
   
    if ((mCallback.midiOutputCallback != NULL) && (packetList->numPackets > 0))
    {
        mCallback.midiOutputCallback(mCallback.userData,
                                     &inTimeStamp, 0, packetList);
    }
      
    return noErr;
}
