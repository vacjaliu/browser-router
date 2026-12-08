#!/usr/bin/env ruby
# Adds the native macOS Swift sources to the Runner target (idempotent).
require 'xcodeproj'
project = Xcodeproj::Project.open(File.expand_path('../macos/Runner.xcodeproj', __dir__))
target = project.targets.find { |t| t.name == 'Runner' }
group = project.main_group['Runner']
%w[RuleStore.swift BrowserResolver.swift RedirectResolver.swift RouterPlugin.swift].each do |name|
  next if group.files.any? { |f| f.path == name }
  ref = group.new_reference(name)
  target.source_build_phase.add_file_reference(ref)
end
project.save
puts 'macos_pbxproj_ok'
