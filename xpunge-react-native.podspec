require "json"
package = JSON.parse(File.read(File.join(__dir__, "package.json")))

Pod::Spec.new do |s|
  s.name         = "xpunge-react-native"
  s.version      = package["version"]
  s.summary      = package["description"]
  s.homepage     = package["homepage"]
  s.license      = { :type => "Commercial", :file => "LICENSE" }
  s.authors      = { "markatlarge" => "info@markatlarge.com" }
  s.platforms    = { :ios => "14.0" }
  s.source       = { :git => "https://github.com/markatlarge/xpunge-react-native.git", :tag => "#{s.version}" }

  s.source_files   = "ios/**/*.{h,m,swift}"
  s.resources      = "ios/Resources/model.mlenc"

  s.dependency "React-Core"
  s.swift_version = "5.0"
end
