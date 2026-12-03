#import "FTReactNativeSessionReplay.h"
#import "FTGuanceReplayImports.h"
#import FT_GUANCE_REPLAY_HEADER(FTRumSessionReplay.h)
#import FT_GUANCE_REPLAY_HEADER(FTSessionReplayConfig+FrameworkIntegration.h)
#import <React/RCTConvert.h>
#import "FTRCTTextViewRecorder.h"
@implementation FTReactNativeSessionReplay
@synthesize bridge = _bridge;

RCT_EXPORT_MODULE()

// Example method
// See // https://reactnative.dev/docs/native-modules-ios
RCT_REMAP_METHOD(sessionReplayConfig,
                 context:(NSDictionary *)context
                 resolve:(RCTPromiseResolveBlock)resolve
                 reject:(RCTPromiseRejectBlock)reject){
  [self sessionReplayConfig:context resolve:resolve reject:reject];
}


#ifdef RCT_NEW_ARCH_ENABLED
- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:(const facebook::react::ObjCTurboModule::InitParams &)params {
  return std::make_shared<facebook::react::NativeFTReactNativeSessionReplaySpecJSI>(params);
}
#endif
- (void)sessionReplayConfig:(NSDictionary *)context resolve:(RCTPromiseResolveBlock)resolve reject:(RCTPromiseRejectBlock)reject{
  FTSessionReplayConfig *config = [[FTSessionReplayConfig alloc]init];
  if ([context.allKeys containsObject:@"sessionReplaySamplingRate"]) {
    config.sessionReplaySamplingRate = [RCTConvert double:context[@"sessionReplaySamplingRate"]];
  } else if ([context.allKeys containsObject:@"sampleRate"]) {
    config.sessionReplaySamplingRate = [RCTConvert double:context[@"sampleRate"]] * 100;
  }
  if ([context.allKeys containsObject:@"sessionReplayOnErrorSamplingRate"]) {
    config.sessionReplayOnErrorSamplingRate = [RCTConvert double:context[@"sessionReplayOnErrorSamplingRate"]];
  } else if ([context.allKeys containsObject:@"sessionReplayOnErrorSampleRate"]) {
    config.sessionReplayOnErrorSamplingRate = [RCTConvert double:context[@"sessionReplayOnErrorSampleRate"]] * 100;
  }
  if([context.allKeys containsObject:@"privacy"]){
    int privacy = [context[@"privacy"] intValue];
    config.privacy = (FTSRPrivacy)privacy;
  }
  
  // Handle fine-grained privacy settings (overrides deprecated privacy setting if provided)
  if([context.allKeys containsObject:@"touchPrivacy"]){
    NSString *touchPrivacy = [RCTConvert NSString:context[@"touchPrivacy"]];
    if ([touchPrivacy isEqualToString:@"SHOW"]) {
      config.touchPrivacy = FTTouchPrivacyLevelShow;
    } else if ([touchPrivacy isEqualToString:@"HIDE"]) {
      config.touchPrivacy = FTTouchPrivacyLevelHide;
    }
  }
  
  if([context.allKeys containsObject:@"textAndInputPrivacy"]){
    NSString *textAndInputPrivacy = [RCTConvert NSString:context[@"textAndInputPrivacy"]];
    if ([textAndInputPrivacy isEqualToString:@"MASK_SENSITIVE_INPUTS"]) {
      config.textAndInputPrivacy = FTTextAndInputPrivacyLevelMaskAllInputs;
    } else if ([textAndInputPrivacy isEqualToString:@"MASK_ALL_INPUTS"]) {
      config.textAndInputPrivacy = FTTextAndInputPrivacyLevelMaskAllInputs;
    } else if ([textAndInputPrivacy isEqualToString:@"MASK_ALL"]) {
      config.textAndInputPrivacy = FTTextAndInputPrivacyLevelMaskAll;
    }
  }
  
  if([context.allKeys containsObject:@"imagePrivacy"]){
    NSString *imagePrivacy = [RCTConvert NSString:context[@"imagePrivacy"]];
    if ([imagePrivacy isEqualToString:@"MASK_NON_BUNDLED_ONLY"]) {
      config.imagePrivacy = FTImagePrivacyLevelMaskNonBundledOnly;
    } else if ([imagePrivacy isEqualToString:@"MASK_ALL"]) {
      config.imagePrivacy = FTImagePrivacyLevelMaskAll;
    } else if ([imagePrivacy isEqualToString:@"MASK_NONE"]) {
      config.imagePrivacy = FTImagePrivacyLevelMaskNone;
    }
  }
  
  if([context.allKeys containsObject:@"enableLinkRUMKeys"]){
    NSArray *rumKeys = context[@"enableLinkRUMKeys"];
    if([rumKeys isKindOfClass:[NSArray class]]){
      config.enableLinkRUMKeys = rumKeys;
    }
  }
  FTRCTTextViewRecorder *recorder = [[FTRCTTextViewRecorder alloc]initWithUIManager:_bridge.uiManager];
  [config setAdditionalNodeRecorders:@[recorder]];
  [[FTRumSessionReplay sharedInstance] startWithSessionReplayConfig:config];
  resolve(nil);
}
+ (BOOL)requiresMainQueueSetup {
  return NO;
}
@end
