# Giọng ViFastTts: thư viện động vifasttts.framework (Rust + ONNX Runtime 1.30 link
# tĩnh bên trong). Build bằng native/vifasttts/build_ios.sh trên macOS.
Pod::Spec.new do |s|
  s.name             = 'vifasttts'
  s.version          = '0.3.5'
  s.summary          = 'ViFastTts C ABI (Vietnamese TTS) for the reader app.'
  s.homepage         = 'https://github.com/vifast-oss/ViFastTts'
  s.license          = { :type => 'MIT OR Apache-2.0' }
  s.author           = 'vifast-oss'
  s.source           = { :path => '.' }
  s.platform         = :ios, '15.1'
  s.vendored_frameworks = 'vifasttts.xcframework'
end
