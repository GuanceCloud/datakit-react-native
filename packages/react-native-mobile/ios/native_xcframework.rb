require 'digest'
require 'fileutils'
require 'tmpdir'

module FTNativeXCFramework
  VERSION = '1.6.9'.freeze
  RELEASE = "https://github.com/GuanceCloud/datakit-ios/releases/download/#{VERSION}".freeze
  SANDBOX_DIRECTORY = 'GuanceXCFrameworks'.freeze
  PRODUCTS = {
    'FTMobileReactNativeSDK' => 'GuanceSDK',
    'FTSessionReplayReactNative' => 'GuanceSessionReplay',
  }.freeze
  DIGESTS = {
    'GuanceSDK' => '839c9495a56baed5ea5d3e1867317329badaa465020fcf49d11219001646acd0',
    'GuanceSessionReplay' => 'e8245354734a8c0423a7e9e1a1b8dddea1530a9c773f9bea1ef212c241c9f2ca',
    'GuanceSDK-Dynamic' => 'f7fa2567298f1d5fb63cde29b928687cf70f1f1171e5c11c31d10b631712010c',
    'GuanceSessionReplay-Dynamic' => '28fb07957778b1f591c2203edecd3055167b5402c299624e6afcdba36940c466',
  }.freeze

  def self.install(target, product)
    dynamic = target.build_as_dynamic?
    name = "#{product}#{dynamic ? '-Dynamic' : ''}.xcframework"
    digest = DIGESTS.fetch(File.basename(name, '.xcframework'))
    cache = File.expand_path('~/Library/Caches/guance-react-native/xcframeworks')
    version_cache = File.join(cache, VERSION)
    FileUtils.mkdir_p(version_cache)
    zip = File.join(version_cache, "#{name}.zip")
    # CocoaPods uses the outer bundle name to find and link the inner framework.
    destination = target.sandbox.root.join(SANDBOX_DIRECTORY, target.label, digest, "#{product}.xcframework")

    File.open("#{zip}.lock", File::RDWR | File::CREAT) do |lock|
      lock.flock(File::LOCK_EX)
      unless File.file?(zip)
        Dir.mktmpdir('download-', version_cache) do |temporary|
          download = File.join(temporary, 'asset.zip')
          arguments = %w[--fail --silent --show-error --location --retry 2]
          arguments += ['--output', download, "#{RELEASE}/#{name}.zip"]
          # Propagate a failed download to pod install before publishing the cache entry.
          Pod::Executable.execute_command('curl', arguments, true)
          verify(download, digest, name)
          File.rename(download, zip)
        end
      end
      verify(zip, digest, name)

      unless File.file?(File.join(destination, 'Info.plist'))
        parent = File.dirname(destination)
        FileUtils.mkdir_p(parent)
        Dir.mktmpdir('extract-', parent) do |temporary|
          Pod::Executable.execute_command('/usr/bin/ditto', ['-x', '-k', zip, temporary])
          framework = File.join(temporary, name)
          raise "Invalid Guance XCFramework archive #{name}" unless File.file?(File.join(framework, 'Info.plist'))

          File.rename(framework, destination)
        end
      end
    end
    destination
  end

  def self.privacy_manifest(framework)
    info = Xcodeproj::Plist.read_from_path(framework.join('Info.plist'))
    device = info.fetch('AvailableLibraries').find do |library|
      library['SupportedPlatform'] == 'ios' && !library['SupportedPlatformVariant']
    end
    manifest = framework.join(device.fetch('LibraryIdentifier'), device.fetch('LibraryPath'), 'PrivacyInfo.xcprivacy') if device
    raise Pod::Informative, "Missing iOS privacy manifest in #{framework}" unless manifest&.file?

    manifest
  end

  def self.verify(zip, digest, name)
    actual = Digest::SHA256.file(zip).hexdigest
    raise "SHA-256 mismatch for #{name}.zip (expected #{digest}, got #{actual})" unless actual == digest
  end

  if defined?(Pod::Installer::Analyzer)
    require 'cocoapods/xcode/xcframework'

    class InstalledAssets < Pod::Sandbox::FileAccessor
      def initialize(accessor, framework, manifest)
        super(accessor.path_list, accessor.spec_consumer)
        @guance_framework = framework
        @guance_manifest = manifest
      end

      def vendored_frameworks
        super + [@guance_framework]
      end

      def resource_bundles
        return super unless @guance_manifest

        super.merge("#{@guance_framework.basename('.xcframework')}Privacy" => [@guance_manifest])
      end
    end

    module ResolvedTargets
      private

      def generate_pod_targets(*args)
        super.tap do |targets|
          targets.each do |target|
            product = PRODUCTS[target.pod_name]
            next unless product

            framework = FTNativeXCFramework.install(target, product)
            manifest = FTNativeXCFramework.privacy_manifest(framework) if target.build_as_static?
            target.file_accessors.map! do |accessor|
              accessor.spec.name == target.pod_name ? InstalledAssets.new(accessor, framework, manifest) : accessor
            end
          end
        end
      end
    end

    module ScopedXCFramework
      def initialize(target_name, path)
        framework = Pathname.new(path)
        if PRODUCTS[target_name] == framework.basename('.xcframework').to_s &&
           framework.dirname.dirname.dirname.basename.to_s == SANDBOX_DIRECTORY
          # CocoaPods normally stages by spec name. Mixed variants need separate output paths.
          target_name = framework.dirname.dirname.basename.to_s
        end
        super(target_name, path)
      end
    end

    Pod::Installer::Analyzer.prepend(ResolvedTargets)
    Pod::Xcode::XCFramework.prepend(ScopedXCFramework)
  end
end
