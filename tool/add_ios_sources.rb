#!/usr/bin/env ruby
# Adds the native Swift sources to the Runner target (idempotent).
require 'xcodeproj'
project = Xcodeproj::Project.open(File.expand_path('../ios/Runner.xcodeproj', __dir__))
target = project.targets.find { |t| t.name == 'Runner' }
group = project.main_group['Runner']
%w[RouterPlugin.swift RuleStore.swift BrowserCatalog.swift LinkRouter.swift RedirectResolver.swift InAppBrowserViewController.swift].each do |name|
  next if group.files.any? { |f| f.path == name }
  ref = group.new_reference(name)
  target.source_build_phase.add_file_reference(ref)
end
unless group.files.any? { |f| f.path == 'Runner.entitlements' }
  group.new_reference('Runner.entitlements')
end
project.save
puts 'ok'
