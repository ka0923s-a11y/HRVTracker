.PHONY: project build test validate open

project:
	./scripts/generate-project.sh

build:
	./scripts/build-simulator.sh

test: validate
	./scripts/test-core.sh

validate:
	python3 ./scripts/validate-project.py

open: project
	open HRVTracker.xcodeproj
