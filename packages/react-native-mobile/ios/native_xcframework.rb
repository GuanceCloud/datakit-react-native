require 'digest'
require 'fileutils'
require 'tmpdir'

module FTNativeXCFramework
  VERSION = '1.6.10'.freeze
  RELEASE = "https://github.com/GuanceCloud/datakit-ios/releases/download/#{VERSION}".freeze
  SANDBOX_DIRECTORY = 'GuanceXCFrameworks'.freeze
  SWIFT_LIBRARY_SEARCH_PATHS = '$(inherited) "$(TOOLCHAIN_DIR)/usr/lib/swift/$(PLATFORM_NAME)"'.freeze
  PRODUCTS = {
    'FTMobileReactNativeSDK' => 'GuanceSDK',
    'FTSessionReplayReactNative' => 'GuanceSessionReplay',
  }.freeze
  DIGESTS = {
    'GuanceSDK' => '88b54d992327c0ae8216e22146835797f0c26b70701a2cc750568552442ee17c',
    'GuanceSessionReplay' => '1c68b43b83ed07aeb30ec6813ad16abdfc1a8a14c2ce39565cbc1cb2aab02fca',
  }.freeze

  def self.enabled?
    ENV['GUANCE_USE_XCFRAMEWORK'] != '0'
  end

  def self.owned_dynamic_product(target)
    PRODUCTS[target.pod_name] if enabled? && target.build_as_dynamic?
  end

  def self.archive_link_path(target, product)
    "${PODS_XCFRAMEWORKS_BUILD_DIR}/#{target.label}/#{product}.framework/#{product}"
  end

  def self.install(target, product)
    name = "#{product}.xcframework"
    digest = DIGESTS.fetch(product)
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
          next unless FTNativeXCFramework.enabled?

          targets.each do |target|
            product = PRODUCTS[target.pod_name]
            next unless product

            framework = FTNativeXCFramework.install(target, product)
            manifest = FTNativeXCFramework.privacy_manifest(framework)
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
          # CocoaPods normally stages by spec name. Each Pod variant has its own build phase.
          target_name = framework.dirname.dirname.basename.to_s
        end
        super(target_name, path)
      end
    end

    module DynamicPodLinker
      def frameworks
        product = owned_guance_archive
        product ? super - [product] : super
      end

      def other_ldflags
        product = owned_guance_archive
        return super unless product

        # Keep native code and categories in the owning dylib. Dependents get
        # the framework from CocoaPods, without linking its archive again.
        archive = FTNativeXCFramework.archive_link_path(target, product)
        super + ['-force_load', %Q("#{archive}")]
      end

      private

      def owned_guance_archive
        FTNativeXCFramework.owned_dynamic_product(target) if library_xcconfig?
      end
    end

    module DynamicArchiveOutput
      private

      def add_copy_xcframeworks_script_phase(native_target)
        super
        product = FTNativeXCFramework.owned_dynamic_product(target)
        return unless product

        # Xcode treats -force_load inputs as file dependencies. CocoaPods
        # declares the framework directory, so also declare the binary itself.
        archive = FTNativeXCFramework.archive_link_path(target, product)
        output_list = target.copy_xcframeworks_script_output_files_path
        if use_input_output_paths? && output_list.file?
          paths = output_list.readlines(chomp: true)
          output_list.write((paths | [archive]).join("\n") + "\n")
        else
          phase = native_target.shell_script_build_phases.find { |item| item.name == '[CP] Copy XCFrameworks' }
          phase.output_paths |= [archive] if phase
        end
      end
    end

    Pod::Installer::Analyzer.prepend(ResolvedTargets)
    Pod::Xcode::XCFramework.prepend(ScopedXCFramework)
    Pod::Target::BuildSettings::PodTargetSettings.prepend(DynamicPodLinker)
    Pod::Installer::Xcode::PodsProjectGenerator::PodTargetIntegrator.prepend(DynamicArchiveOutput)
  end
end
