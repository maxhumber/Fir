SIM ?= $(shell xcrun simctl list devices available | awk '\
	/^--/ { ios = /^-- iOS 27/ } \
	ios && /iPhone/ && !/Duo/ && match($$0, /[A-F0-9-]{36}/) { id = substr($$0, RSTART, RLENGTH) } \
	END { if (id) print id }')
SIM_ID := $(if $(filter check,$(MAKECMDGOALS)),$(SIM))

.PHONY: format lint check build

format:
	xcrun swift-format format -i --recursive App Tests UITests

lint:
	xcrun swift-format lint --strict --recursive App Tests UITests

check: lint
	$(if $(SIM_ID),,$(error Install an iOS 27 iPhone simulator or pass SIM=<UUID>))
	xcodebuild test -project Fir.xcodeproj -scheme Fir -destination 'id=$(SIM_ID)' -derivedDataPath build -quiet

build:
	xcodebuild build -project Fir.xcodeproj -scheme Fir -destination 'generic/platform=iOS Simulator' -derivedDataPath build -quiet
