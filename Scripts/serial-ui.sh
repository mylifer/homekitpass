#!/bin/bash
# Test-only target in the disposable CI checkout.
set -euo pipefail
ruby <<'RUBY'
require 'xcodeproj'
project = Xcodeproj::Project.open('HomePass.xcodeproj')
app = project.targets.find { |t| t.name == 'HomePass' }
target = project.new_target(:ui_test_bundle, 'SerialUITests', :ios, '17.0')
target.add_dependency(app)
target.add_file_references([project.main_group.new_file('UITests/SerialTests.swift')])
target.build_configurations.each do |config|
  config.build_settings.merge!({'PRODUCT_NAME'=>'SerialUITests','TEST_TARGET_NAME'=>'HomePass','GENERATE_INFOPLIST_FILE'=>'YES','PRODUCT_BUNDLE_IDENTIFIER'=>'com.mylifer.homekitpass.serialtests','SWIFT_VERSION'=>'5.0'})
end
project.save
scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(app,target)
scheme.save_as(project.path,'SerialUITests',true)
RUBY
id=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for k,group in json.load(sys.stdin)["devices"].items() if "iOS-26" in k for d in group if "iPhone" in d["name"]))')
xcrun simctl boot "$id"
xcrun simctl bootstatus "$id" -b
mkdir -p captures
(
  while sleep 5; do
    pid=$(pgrep -x HomePass | head -1 || true)
    if [[ -n "$pid" ]]; then
      for i in 1 2 3 4 5 6 7 8; do
        sleep 10
        kill -0 "$pid" 2>/dev/null || break
        sample "$pid" 1 10 -file "captures/trace-$i.txt" || true
      done
      break
    fi
  done
) &
monitor=$!
trap 'kill "$monitor" 2>/dev/null || true' EXIT
only=(-only-testing:SerialUITests)
if [[ -n "${TESTS:-}" ]]; then
  only=()
  for name in $TESTS; do only+=("-only-testing:SerialUITests/SerialTests/$name"); done
fi
xcodebuild test -project HomePass.xcodeproj -scheme SerialUITests -destination "platform=iOS Simulator,id=$id" -parallel-testing-enabled NO "${only[@]}" -resultBundlePath SerialResult.xcresult SWIFT_ACTIVE_COMPILATION_CONDITIONS='DEBUG PREVIEW_INVENTORY'
