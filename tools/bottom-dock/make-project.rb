require "fileutils"
require "xcodeproj"

directory = File.expand_path(ARGV.fetch(0))
FileUtils.mkdir_p(directory)
source = "BottomDockUITests.swift"
FileUtils.cp(File.join(__dir__, source), directory)
project_path = File.join(directory, "BottomDockQA.xcodeproj")
project = Xcodeproj::Project.new(project_path)
target = project.new_target(:ui_test_bundle, "BottomDockUITests", :ios, "17.0")
target.source_build_phase.add_file_reference(project.main_group.new_file(source))
target.build_configurations.each do |configuration|
  configuration.build_settings.merge!(
    "GENERATE_INFOPLIST_FILE" => "YES",
    "PRODUCT_BUNDLE_IDENTIFIER" => "app.monologue.bottom-dock-qa",
    "SWIFT_VERSION" => "5.0",
    "TARGETED_DEVICE_FAMILY" => "1"
  )
end
project.save

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(target, false)
scheme.add_test_target(target)
scheme.save_as(project_path, "BottomDockQA", true)
