# react-native-mobile

Base On Guance Android iOS React Native SDK

## Installation

```sh
npm install @cloudcare/react-native-mobile
```

On iOS, set the deployment target to iOS 15.0 or later and run `pod install` from the app’s `ios` directory. CocoaPods downloads the prebuilt static GuanceSDK XCFramework and verifies its SHA-256 checksum.

If the app already uses GuanceSDK through CocoaPods, use the same mode for every `pod install`, including CI:

```diff
-pod install
+GUANCE_USE_XCFRAMEWORK=0 pod install
```

This uses the GuanceSDK CocoaPod version required by the React Native SDK.

## Usage

```js
import {
  FTMobileReactNative,
  FTReactNativeLog,
  FTReactNativeTrace,
  FTReactNativeRUM,
  FTMobileConfig,
  FTLogConfig,
  FTTraceConfig,
  FTRUMConfig,
  MonitorType,
  TraceType
} from '@cloudcare/react-native-mobile';

// ...

```

## More

[View Doc Here](https://docs.guance.com/real-user-monitoring/react-native/app-access/)

## License

Apache 2.0
