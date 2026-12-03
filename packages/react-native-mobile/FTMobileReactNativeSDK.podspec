require "json"

package = JSON.parse(File.read(File.join(__dir__, "package.json")))
require_relative "ios/native_xcframework"

folly_compiler_flags = '-DFOLLY_NO_CONFIG -DFOLLY_MOBILE=1 -DFOLLY_USE_LIBCPP=1 -Wno-comma -Wno-shorten-64-to-32'

Pod::Spec.new do |s|
  s.name         = "FTMobileReactNativeSDK"
  s.version      = package["version"]
  s.summary      = package["description"]
  s.homepage     = package["homepage"]
  s.license      = package["license"]
  s.authors      = package["author"]

  s.platforms    = { :ios => "15.0" }
  s.source       = { :git => "https://github.com/GuanceCloud/datakit-react-native.git", :tag => "#{s.version}" }


  s.source_files = "ios/**/*.{h,m,mm,swift}"
  s.private_header_files = "ios/FTJSLongTaskMonitor.h", "ios/FTWebSocketMetadataStore.h", "ios/FTReactNativeWebSocket.h", "ios/FTReactNativeResource.h", "ios/FTWebSocketResourceData.h"
  s.frameworks = "CFNetwork"
  s.libraries = "z", "sqlite3", "c++"


  s.dependency "React-Core"
  s.dependency "GuanceSDK", FTNativeXCFramework::VERSION unless FTNativeXCFramework.enabled?
  
    xcconfig = {
    "HEADER_SEARCH_PATHS" => "$(inherited) " +
      "$(PODS_ROOT)/React-RCTFabric/** " +
      "$(PODS_ROOT)/React-FabricComponents/** " +
      "${PODS_CONFIGURATION_BUILD_DIR}/React-Fabric/React_RCTFabric.framework/Headers/** " +
      "$(PODS_CONFIGURATION_BUILD_DIR)/React-FabricComponents/React_FabricComponents.framework/Headers/**",
    "USER_HEADER_SEARCH_PATHS" => "$(inherited) " +
      "$(PODS_ROOT)/React-RCTFabric/** " +
      "$(PODS_ROOT)/React-FabricComponents/** " +
      "${PODS_CONFIGURATION_BUILD_DIR}/React-Fabric/React_RCTFabric.framework/Headers/** " +
      "$(PODS_CONFIGURATION_BUILD_DIR)/React-FabricComponents/React_FabricComponents.framework/Headers/**"
  }

  if FTNativeXCFramework.enabled?
    # Native Swift code is in the binary, even when the bridge and host are Objective-C.
    xcconfig['LIBRARY_SEARCH_PATHS'] = FTNativeXCFramework::SWIFT_LIBRARY_SEARCH_PATHS
    s.user_target_xcconfig = { 'LIBRARY_SEARCH_PATHS' => FTNativeXCFramework::SWIFT_LIBRARY_SEARCH_PATHS }
  end

  if ENV['RCT_NEW_ARCH_ENABLED'] == '1' then
    s.compiler_flags = folly_compiler_flags + " -DRCT_NEW_ARCH_ENABLED=1"
    
    xcconfig.merge!({
      "DEFINES_MODULE" => "YES",
      "CLANG_CXX_LANGUAGE_STANDARD" => "c++17"
    })
  end

  s.pod_target_xcconfig = xcconfig

   if respond_to?(:install_modules_dependencies, true)
    install_modules_dependencies(s)
  end
  
end
