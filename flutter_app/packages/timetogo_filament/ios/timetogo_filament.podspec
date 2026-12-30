Pod::Spec.new do |s|
  s.name             = 'timetogo_filament'
  s.version          = '0.1.0'
  s.summary          = 'Native C++ Google Filament 3D Earth, aircraft instancing, and airport GLB Flutter plugin.'
  s.description      = <<-DESC
Native C++ Google Filament rendering core integrated via FlutterTexture (CVPixelBuffer/Metal) and Dart FFI.
  DESC
  s.homepage         = 'https://timetogo.app'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'TimeToGo Engineering' => 'dev@timetogo.app' }
  s.source           = { :path => '.' }

  s.source_files     = 'Classes/**/*.{h,m,mm}', '../src/**/*.{h,hpp,cpp}'
  s.public_header_files = 'Classes/**/*.h'
  s.dependency 'Flutter'
  s.platform = :ios, '13.0'

  s.frameworks = 'Metal', 'QuartzCore', 'CoreVideo', 'CoreGraphics'
  s.libraries = 'c++'

  # To link Google Filament iOS XCFrameworks, install Filament iOS release into ios/FilamentSDK
  # or pass TIMETOGO_FILAMENT_SDK_DIR via CocoaPods pod_target_xcconfig.
  filament_sdk = ENV['TIMETOGO_FILAMENT_SDK_DIR']
  if filament_sdk && File.exist?("#{filament_sdk}/include/filament/Engine.h")
    s.pod_target_xcconfig = {
      'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
      'CLANG_CXX_LIBRARY' => 'libc++',
      'GCC_PREPROCESSOR_DEFINITIONS' => 'TIMETOGO_HAS_FILAMENT=1',
      'HEADER_SEARCH_PATHS' => "\"$(PODS_TARGET_SRCROOT)/../src\" \"#{filament_sdk}/include\"",
      'LIBRARY_SEARCH_PATHS' => "\"#{filament_sdk}/lib/$(PLATFORM_NAME)\"",
      'OTHER_LDFLAGS' => '-lfilament -lbackend -lfilabridge -lfilaflat -lfilamat -lgltfio_core -lutils -lgeometry -libl',
      'DEFINES_MODULE' => 'YES',
    }
  else
    s.pod_target_xcconfig = {
      'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
      'CLANG_CXX_LIBRARY' => 'libc++',
      'GCC_PREPROCESSOR_DEFINITIONS' => 'TIMETOGO_HAS_FILAMENT=0',
      'HEADER_SEARCH_PATHS' => '"$(PODS_TARGET_SRCROOT)/../src"',
      'DEFINES_MODULE' => 'YES',
    }
  end
end
