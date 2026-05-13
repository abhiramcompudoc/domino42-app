#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"
require "xcodeproj"

ROOT = File.expand_path("..", __dir__)
PROJECT_PATH = File.join(ROOT, "Domino42iOS.xcodeproj")
APP_DIR = File.join(ROOT, "Domino42iOS")
INFO_PLIST = File.join(APP_DIR, "Info.plist")

def add_files(project, group, target, file_paths, build_phase: :sources)
  file_paths.each do |path|
    rel = Pathname.new(path).relative_path_from(Pathname.new(ROOT)).to_s
    file_ref = group.new_file(rel)
    case build_phase
    when :sources
      target.add_file_references([file_ref])
    when :resources
      target.add_resources([file_ref])
    else
      raise "Unknown build_phase: #{build_phase}"
    end
  end
end

FileUtils.rm_rf(PROJECT_PATH)
FileUtils.mkdir_p(APP_DIR)

unless File.exist?(INFO_PLIST)
  File.write(
    INFO_PLIST,
    <<~PLIST
      <?xml version="1.0" encoding="UTF-8"?>
      <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      <plist version="1.0">
      <dict>
        <key>CFBundleDevelopmentRegion</key>
        <string>$(DEVELOPMENT_LANGUAGE)</string>
        <key>CFBundleDisplayName</key>
        <string>Domino42</string>
        <key>CFBundleExecutable</key>
        <string>$(EXECUTABLE_NAME)</string>
        <key>CFBundleIdentifier</key>
        <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
        <key>CFBundleInfoDictionaryVersion</key>
        <string>6.0</string>
        <key>CFBundleName</key>
        <string>$(PRODUCT_NAME)</string>
        <key>CFBundlePackageType</key>
        <string>APPL</string>
        <key>CFBundleShortVersionString</key>
        <string>1.0</string>
        <key>CFBundleVersion</key>
        <string>1</string>
        <key>LSRequiresIPhoneOS</key>
        <true/>
        <key>UIApplicationSceneManifest</key>
        <dict>
          <key>UIApplicationSupportsMultipleScenes</key>
          <false/>
        </dict>
        <key>UILaunchScreen</key>
        <dict/>
        <key>UIRequiredDeviceCapabilities</key>
        <array>
          <string>armv7</string>
        </array>
        <key>UISupportedInterfaceOrientations</key>
        <array>
          <string>UIInterfaceOrientationPortrait</string>
          <string>UIInterfaceOrientationLandscapeLeft</string>
          <string>UIInterfaceOrientationLandscapeRight</string>
        </array>
      </dict>
      </plist>
    PLIST
  )
end

project = Xcodeproj::Project.new(PROJECT_PATH)

main_group = project.main_group
sources_group = main_group.new_group("Sources")
app_support_group = main_group.new_group("Domino42iOS")
app_support_group.new_file("Domino42iOS/Info.plist")

game_core_target = project.new_target(:framework, "GameCore", :ios, "16.0")
game_ai_target = project.new_target(:framework, "GameAI", :ios, "16.0")
game_ui_target = project.new_target(:framework, "GameUI", :ios, "16.0")
app_target = project.new_target(:application, "Domino42iOS", :ios, "16.0")

# Dependencies
app_target.add_dependency(game_ui_target)
game_ui_target.add_dependency(game_core_target)
game_ui_target.add_dependency(game_ai_target)
game_ai_target.add_dependency(game_core_target)

# Build settings (minimal + simulator-friendly)
app_target.build_configurations.each do |c|
  c.build_settings["INFOPLIST_FILE"] = "Domino42iOS/Info.plist"
  c.build_settings["PRODUCT_BUNDLE_IDENTIFIER"] = "com.example.Domino42iOS"
  c.build_settings["CODE_SIGN_STYLE"] = "Automatic"
  c.build_settings["DEVELOPMENT_TEAM"] = ""
  c.build_settings["TARGETED_DEVICE_FAMILY"] = "1,2"
  c.build_settings["IPHONEOS_DEPLOYMENT_TARGET"] = "16.0"
  c.build_settings["SWIFT_VERSION"] = "5.0"
end

[game_core_target, game_ai_target, game_ui_target].each do |t|
  t.build_configurations.each do |c|
    c.build_settings["IPHONEOS_DEPLOYMENT_TARGET"] = "16.0"
    c.build_settings["SWIFT_VERSION"] = "5.0"
    c.build_settings["CODE_SIGN_STYLE"] = "Automatic"
    c.build_settings["DEVELOPMENT_TEAM"] = ""
    c.build_settings["GENERATE_INFOPLIST_FILE"] = "YES"
  end
end

# File wiring
core_group = sources_group.new_group("GameCore")
ai_group = sources_group.new_group("GameAI")
ui_group = sources_group.new_group("GameUI")
app_group = sources_group.new_group("Domino42App")

core_files = Dir.glob(File.join(ROOT, "Sources/GameCore/**/*.swift")).sort
ai_files = Dir.glob(File.join(ROOT, "Sources/GameAI/**/*.swift")).sort
ui_swift_files = Dir.glob(File.join(ROOT, "Sources/GameUI/**/*.swift")).sort
app_files = Dir.glob(File.join(ROOT, "Sources/Domino42App/**/*.swift")).sort

add_files(project, core_group, game_core_target, core_files, build_phase: :sources)
add_files(project, ai_group, game_ai_target, ai_files, build_phase: :sources)
add_files(project, ui_group, game_ui_target, ui_swift_files, build_phase: :sources)
add_files(project, app_group, app_target, app_files, build_phase: :sources)

ui_resource_files = Dir.glob(File.join(ROOT, "Sources/GameUI/Resources/**/*")).reject { |p| File.directory?(p) }.sort
app_resource_files = Dir.glob(File.join(ROOT, "Sources/Domino42App/Resources/**/*")).reject { |p| File.directory?(p) }.sort

add_files(project, ui_group.new_group("Resources"), game_ui_target, ui_resource_files, build_phase: :resources)
add_files(project, app_group.new_group("Resources"), app_target, app_resource_files, build_phase: :resources)

# Ensure critical tile/pip PNGs are always present in the app bundle. This avoids “blank dominoes”
# when frameworks/resources aren’t embedded exactly right.
add_files(project, app_group, app_target, ui_resource_files, build_phase: :resources)

project.save
puts "Generated #{PROJECT_PATH}"

