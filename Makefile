.PHONY: test test-python test-swift format

test: test-python test-swift test-renderer test-app

test-python:
	cd artwork-factory && python3 -m pytest

test-swift:
	cd packages/ColoringCore && swift test

test-renderer:
	cd packages/ColoringRenderer && swift test

test-app:
	cd apps/ios && swift build

test-ios-project:
	cd apps/ios && xcodegen generate && xcodebuild -project ColorRewind.xcodeproj -scheme ColorRewind -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build

format:
	@echo "Formatting is intentionally deferred until the first toolchain-specific formatter is selected."
