# Switchboard

Switchboard is a native macOS app for running user-configured AI assistant CLIs in project-scoped terminal sessions.

## Requirements

- macOS 26 or newer
- Xcode
- XcodeGen
- Metal Toolchain (`xcodebuild -downloadComponent MetalToolchain` if Xcode reports it missing)

## Development

```sh
make build
make release
make test
make run
```

Projects and terminal tab definitions are stored in `~/.oneo/switchboard/config.json`. Tabs are managed in Settings (`Command-,`) and selected by their visible position with `Command-1` through `Command-9`. Git status refreshes automatically after project file changes. Terminal sessions exist only for the lifetime of the app.
