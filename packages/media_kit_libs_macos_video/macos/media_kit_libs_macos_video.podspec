Pod::Spec.new do |s|
  s.name = 'media_kit_libs_macos_video'
  s.version = '1.1.4.1'
  s.summary = 'Pinned libmpv framework for Soft Vault.'
  s.homepage = 'https://github.com/poyal/soft-vault'
  s.license = { :type => 'MIT', :file => '../LICENSE' }
  s.author = 'Soft Vault'
  s.source = { :path => '.' }
  s.platform = :osx, '12.0'
  s.swift_version = '5.0'
  s.source_files = 'Classes/*.swift'
  s.dependency 'FlutterMacOS'
  s.vendored_frameworks = 'Frameworks/Mpv.framework'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
