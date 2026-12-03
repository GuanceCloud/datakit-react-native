#pragma once

// Replay is a separate framework in the binary distribution and a GuanceSDK
// subspec in the CocoaPods distribution.
#if __has_include(<GuanceSessionReplay/FTRumSessionReplay.h>)
#define FT_GUANCE_REPLAY_HEADER(name) <GuanceSessionReplay/name>
#else
#define FT_GUANCE_REPLAY_HEADER(name) <GuanceSDK/name>
#endif
