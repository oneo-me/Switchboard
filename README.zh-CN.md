<p align="center">
  <img src="logo.png" width="128" alt="Switchboard">
</p>

[English](README.md) | **简体中文**

# Switchboard

Switchboard 是一款原生 macOS 应用，用于在项目作用域的终端会话中运行用户配置的 AI 助手 CLI。

![Switchboard preview](preview.png)

## 系统要求

- macOS 26 或更高版本
- Xcode
- XcodeGen
- Metal Toolchain（若 Xcode 提示缺失，运行 `xcodebuild -downloadComponent MetalToolchain`）

## 开发

```sh
make build
make release
make test
make run
```

项目与终端标签定义存储在 `~/.oneo/switchboard/config.json`。标签在设置（`Command-,`）中管理，通过 `Command-1` 至 `Command-9` 按可见位置选择。Git 状态在项目文件变更后自动刷新。终端会话仅在应用运行期间存在。
