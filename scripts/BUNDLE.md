# BuddyPulse 打包说明

## 快速打包

```bash
# Release .app
./scripts/bundle.sh

# Release .app + .dmg
./scripts/bundle.sh --dmg

# Debug .app（含调试符号，体积更大）
./scripts/bundle.sh --debug
```

产物输出到 `dist/` 目录：
- `dist/BuddyPulse.app` — 可直接运行的 macOS 应用
- `dist/BuddyPulse-{version}.dmg` — 可分发的磁盘映像（`--dmg` 时生成）

## 代码签名

### 有 Developer ID 证书

设置环境变量后打包，会自动使用正式签名：

```bash
export CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)"
./scripts/bundle.sh --dmg
```

正式签名的 app 用户可直接打开，不会触发 Gatekeeper 拦截。

### 无证书（Ad-hoc 签名）

不设置 `CODESIGN_IDENTITY` 时，脚本自动使用 **ad-hoc 签名**（`codesign --sign -`）。

Ad-hoc 签名的作用：
- ✅ 在**打包者本机**可正常运行，不会弹"已损坏"提示
- ✅ 二进制具备有效的代码签名结构
- ⚠️ 分发给**其他 Mac 用户**时，macOS Gatekeeper 仍会拦截

## ⚠️ "已损坏，无法打开" 问题

### 原因

macOS 对从互联网下载的未公证（notarized）应用会添加 **quarantine 隔离属性**（`com.apple.quarantine`），导致系统提示：

> "BuddyPulse.app" 已损坏，无法打开。你应该将它移到废纸篓。

这**不是文件真的损坏**，而是 macOS 的安全策略拦截了未经 Apple 公证的应用。

### 解决方法

用户安装后，在终端执行一次：

```bash
xattr -cr /Applications/BuddyPulse.app
```

或者如果 app 在其他路径：

```bash
xattr -cr /path/to/BuddyPulse.app
```

执行后即可正常打开。

### 原理

`xattr -cr` 递归清除文件的扩展属性（包括 `com.apple.quarantine`），移除隔离标记后 Gatekeeper 不再拦截。

## 打包流程详解

`bundle.sh` 执行以下步骤：

1. **编译** — `swift build [-c release]`
2. **组装 .app 包** — 创建标准 macOS bundle 结构：
   ```
   BuddyPulse.app/
   ├── Contents/
   │   ├── Info.plist
   │   ├── PkgInfo
   │   ├── MacOS/
   │   │   ├── BuddyPulseApp    ← GUI 主程序
   │   │   └── bp               ← CLI 工具
   │   └── Resources/
   │       ├── AppIcon.icns
   │       └── BuddyPulse_BuddyPulseApp.bundle/  ← SPM 资源包
   ```
3. **代码签名** — Developer ID 或 ad-hoc
4. **验证签名** — `codesign --verify`
5. **（可选）创建 DMG** — 含 Applications 快捷方式，方便拖拽安装
