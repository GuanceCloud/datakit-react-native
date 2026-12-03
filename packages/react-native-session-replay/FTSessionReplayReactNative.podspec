require "json"

package = JSON.parse(File.read(File.join(__dir__, "package.json")))
core_manifest = Pod::Executable.execute_command('node', ['-p',
  'require.resolve("@cloudcare/react-native-mobile/package.json", {paths: [process.argv[1]]})', __dir__]).strip
require File.join(File.dirname(core_manifest), 'ios/native_xcframework')
folly_compiler_flags = '-DFOLLY_NO_CONFIG -DFOLLY_MOBILE=1 -DFOLLY_USE_LIBCPP=1 -Wno-comma -Wno-shorten-64-to-32'

Pod::Spec.new do |s|
  s.name         = "FTSessionReplayReactNative"
  s.version      = package["version"]
  s.summary      = package["description"]
  s.homepage     = package["homepage"]
  s.license      = package["license"]
  s.authors      = package["author"]

  s.platforms    = { :ios => "15.0" }
  s.source       = { :git => "https://github.com/GuanceCloud/datakit-react-native.git", :tag => "#{s.version}" }

  s.source_files = "ios/**/*.{h,m,mm,swift}"
  s.dependency "React-Core"
  s.dependency "React-RCTText"
  s.dependency "FTMobileReactNativeSDK", package["version"]
  s.dependency "GuanceSDK/SessionReplay", FTNativeXCFramework::VERSION unless FTNativeXCFramework.enabled?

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
  xcconfig['LIBRARY_SEARCH_PATHS'] = FTNativeXCFramework::SWIFT_LIBRARY_SEARCH_PATHS if FTNativeXCFramework.enabled?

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
