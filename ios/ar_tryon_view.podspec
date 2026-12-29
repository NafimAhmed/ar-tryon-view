#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint ar_tryon_view.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'ar_tryon_view'
  s.version          = '0.0.11'
  s.summary          = 'Native camera overlays for Flutter.'
  s.description      = <<-DESC
Native AVFoundation camera previews with image overlays for Flutter.
                       DESC
  s.homepage         = 'https://github.com/NafimAhmed/ar-tryon-view'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Nafim Ahmed' => 'https://github.com/NafimAhmed' }
  s.source           = { :path => '.' }
  s.source_files = 'ar_tryon_view/Sources/ar_tryon_view/*.swift'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  s.resource_bundles = {'ar_tryon_view_privacy' => ['ar_tryon_view/Sources/ar_tryon_view/PrivacyInfo.xcprivacy']}
end
