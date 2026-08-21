.PHONY: gen build release test run clean

gen:
	xcodegen generate

build: gen
	xcodebuild -project Switchboard.xcodeproj -scheme Switchboard -configuration Debug -derivedDataPath build build -skipPackagePluginValidation

release: gen
	xcodebuild -project Switchboard.xcodeproj -scheme Switchboard -configuration Release -derivedDataPath build build -skipPackagePluginValidation

test: gen
	xcodebuild -project Switchboard.xcodeproj -scheme Switchboard -configuration Debug -derivedDataPath build test -skipPackagePluginValidation

run: build
	open build/Build/Products/Debug/Switchboard.app

clean:
	rm -rf build Switchboard.xcodeproj
