.PHONY: project build test open

project:
	./scripts/generate-project.sh

build:
	./scripts/build-simulator.sh

test:
	./scripts/test-core.sh

open: project
	open HRVTracker.xcodeproj
