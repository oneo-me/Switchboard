# Switchboard

Switchboard is a native macOS app for running user-configured AI assistant CLIs in project-scoped terminal sessions.

## Requirements

- macOS 14 or newer
- Xcode
- XcodeGen
- Metal Toolchain (`xcodebuild -downloadComponent MetalToolchain` if Xcode reports it missing)
- fish installed at `/opt/homebrew/bin/fish`

## Development

```sh
make build
make test
make run
```

Projects and assistant definitions are stored in `~/.oneo/switchboard/config.json`. Terminal sessions exist only for the lifetime of the app.
