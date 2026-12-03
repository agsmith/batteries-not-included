.PHONY: test test-python test-swift format

test: test-python test-swift

test-python:
	cd artwork-factory && python3 -m pytest

test-swift:
	cd packages/ColoringCore && swift test

format:
	@echo "Formatting is intentionally deferred until the first toolchain-specific formatter is selected."
