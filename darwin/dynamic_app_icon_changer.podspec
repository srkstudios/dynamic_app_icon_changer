Pod::Spec.new do |s|
  s.name             = 'dynamic_app_icon_changer'
  s.version          = '1.0.0'
  s.summary          = 'Change app icons at runtime (iOS alternate icons, macOS Dock icon).'
  s.description      = <<-DESC
Flutter plugin for changing app icons dynamically at runtime. Dart calls the
native code directly through dart:ffi.
                       DESC
  s.homepage         = 'https://github.com/srkstudios/dynamic_app_icon_changer'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'SRK Studios' => 'dev@srkstudios.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'dynamic_app_icon_changer/Sources/dynamic_app_icon_changer/**/*.swift'

  s.ios.deployment_target = '15.0'
  s.osx.deployment_target = '12.0'
  s.ios.dependency 'Flutter'
  s.osx.dependency 'FlutterMacOS'

  # Flutter.framework does not contain a i386 slice.
  s.ios.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.osx.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.9'

  s.resource_bundles = {
    'dynamic_app_icon_changer_privacy' => ['dynamic_app_icon_changer/Sources/dynamic_app_icon_changer/PrivacyInfo.xcprivacy']
  }
end
