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

format:
	@echo "Formatting is intentionally deferred until the first toolchain-specific formatter is selected."
