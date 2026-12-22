APP := .build/Runway.app
.PHONY: build test app run

build:
	swift build

test:
	swift test

app:
	swift build -c release --product Runway
	mkdir -p "$(APP)/Contents/MacOS"
	cp Config/Info.plist "$(APP)/Contents/Info.plist"
	cp "$$(swift build -c release --show-bin-path)/Runway" "$(APP)/Contents/MacOS/Runway"
	codesign --force --sign - "$(APP)"
	codesign --verify --strict "$(APP)"

run: app
	open "$(APP)"
