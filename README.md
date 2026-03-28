# BuddyPulse 搭脉 <sub>v1.0.2</sub>

> AI Agent 状态监控工具 — 让 Agent 的工作 **可见、可感知、可追溯**

<p align="center">
  <img src="docs/images/screenshot-latest.png" width="600" alt="BuddyPulse — 纯网格视图，6 个 Agent 不同状态" />
</p>

BuddyPulse 是一个 macOS 原生桌面应用，用于实时可视化 AI Coding Agent 的工作状态。它通过 Unix Domain Socket 接收来自 CLI 工具 `bp` 的状态报告，并在"楼房场景"或"格子间"视图中展示每个 Agent 的动态。

## ✨ 功能特性

- 🏢 **楼房场景** — 一栋楼房背景，3×3 房间窗户网格，每个 Agent 占据一间房间（v1.0 开发中）
- 📋 **格子间视图** — 3×3 网格布局，每个 Agent 占据一个"工位"（紧凑模式）
- 🐱 **像素帧动画** — 基于 spritesheet 的精灵动画系统，GPU 加速渲染
- ⭕ **几何动画** — 零素材依赖的默认动画（跳动圆球、呼吸放缩等）
- 🎨 **9 种状态** — 编码 / 探索 / 执行 / 同步 / 思考 / 等待 / 异常 / 待命 / 离线，各有独立动画和配色
- 🎭 **主题系统** — 支持自定义背景图、帧动画、配色方案，只放一张图就能换肤（[主题指南](docs/custom-themes.md)）
- 🔌 **Unix Socket 通信** — CLI ↔ App 毫秒级实时同步
- 📊 **历史记录** — SQLite 存储状态变更事件，支持 JSON/Markdown 导出
- ⚙️ **可配置** — 离线超时、窗口置顶、日志保留天数
- 🤖 **CodeBuddy 集成** — 内置 Rule 文件，AI Agent 自动报告状态

## 📦 安装

### 前置条件

- macOS 13 (Ventura) 或更高版本
- Swift 5.9+ (Xcode 15+)

### 从源码构建

```bash
git clone <repo-url> BuddyPulse
cd BuddyPulse
swift build
```

构建产物位于 `.build/debug/`：
- `BuddyPulseApp` — 桌面应用
- `bp` — CLI 工具

### 打包成 .app

```bash
# Release 构建 + 打包 .app（输出到 dist/BuddyPulse.app）
./scripts/bundle.sh

# 附带生成 .dmg 安装镜像
./scripts/bundle.sh --dmg

# Debug 快速打包（开发调试用）
./scripts/bundle.sh --debug
```

打包后的 `dist/BuddyPulse.app` 包含：
- 主应用 `BuddyPulseApp`
- CLI 工具 `bp`（位于 `Contents/MacOS/bp`）
- App 图标 + 精灵动画资源

### 启动应用

```bash
# 方式 1: 双击 .app（打包后）
open dist/BuddyPulse.app

# 方式 2: 直接运行二进制（开发调试）
.build/debug/BuddyPulseApp
```

### 准备帧动画素材（可选）

如果你有 [Star-Office-UI](https://github.com/ringhyacinth/Star-Office-UI) 的素材源文件：

```bash
pip3 install Pillow
python3 scripts/prepare_sprites.py --source ~/path/to/Star-Office-UI/frontend
```

没有素材时，应用会自动使用几何图形动画作为 fallback。

## 🚀 快速上手

只需 **2 步**，让你的 AI Agent 状态可视化：

**Step 1.** 给 Agent 设置 Rule — 将 [codebuddy-rule.md](docs/codebuddy-rule.md) 的内容复制为项目的 `.codebuddy/rules/buddypulse-status.mdc` 文件

**Step 2.** 打开 BuddyPulse App — 就能看到 Agent 的实时工作状态了 🎉

### 状态一览

| 状态 | CLI 命令 | 颜色 | 动画 | 含义 |
|------|---------|------|------|------|
| 编码 | `writing` | 🟢 绿色 | 脉冲 | 写代码 / 编辑文件 |
| 探索 | `researching` | 🔵 蓝色 | 旋转 | 读代码 / 搜索 / 分析 |
| 执行 | `executing` | 🟠 橙色 | 弹跳 | 运行命令 / 测试 / 编译 |
| 同步 | `syncing` | 🟣 紫色 | 快速脉冲 | git 操作 / 文件同步 |
| 思考 | `thinking` | 🔵 青色 | 钟摆 | 深度推理 / 规划 |
| 等待 | `waiting` | 🟡 黄色 | 慢脉冲 | 等待用户确认 |
| 异常 | `error` | 🔴 红色 | 抖动 | 遇到错误 / 失败 |
| 待命 | `idle` | ⚪ 灰色 | 呼吸 | 等待指令 |
| 离线 | — | ⚫ 深灰 | — | 超时未响应（自动标记） |

## 🎨 自定义主题

BuddyPulse 支持通过主题包自定义视觉风格。最简单的方式——只需放一张背景图：

```bash
mkdir -p ~/Library/Application\ Support/BuddyPulse/themes/my-theme
cp 你的背景图.png ~/Library/Application\ Support/BuddyPulse/themes/my-theme/background.png
```

也可以完整定义颜色方案、精灵动画和布局参数。详见 **[自定义主题指南](docs/custom-themes.md)**。

## 🏗️ 项目架构

```
BuddyPulse/
├── Sources/
│   ├── BPShared/              # 共享库 — 协议 & 常量
│   │   ├── AgentState.swift       # 9 种状态枚举
│   │   ├── Constants.swift        # 版本号、Socket 路径
│   │   └── SocketMessage.swift    # JSON 消息协议
│   │
│   ├── BPCLICore/             # CLI 核心逻辑
│   │   ├── AgentHelper.swift      # Agent ID 解析辅助
│   │   └── SocketClient.swift     # Unix Socket 客户端
│   │
│   ├── BPAppCore/             # App 核心逻辑
│   │   ├── AgentRegistry.swift    # Agent 内存注册表
│   │   ├── HistoryStore.swift     # SQLite 历史记录
│   │   ├── LogExporter.swift      # 日志导出
│   │   ├── OfficeGridLayout.swift # 格子间布局计算
│   │   └── Settings.swift         # 用户配置
│   │
│   ├── bp/                    # CLI 可执行入口
│   │   └── BP.swift               # 11 个子命令
│   │
│   └── BuddyPulseApp/        # macOS App
│       ├── AppDelegate.swift      # 应用生命周期
│       ├── MainWindow.swift       # 主窗口
│       ├── Animation/             # 帧动画系统
│       │   ├── SpriteAnimator.swift   # contentsRect 驱动
│       │   ├── SpriteSheet.swift      # spritesheet 解析
│       │   ├── SpriteCache.swift      # 状态→素材映射
│       │   └── GeometricAnimator.swift # 几何 fallback
│       ├── Server/
│       │   └── SocketServer.swift # Socket 服务端
│       ├── Views/                 # AppKit 视图
│       └── Resources/Sprites/     # PNG 帧动画素材
│
├── Tests/                     # 55 个测试
├── docs/                      # 文档
│   ├── codebuddy-rule.md         # CodeBuddy Rule 说明
│   └── custom-themes.md          # 自定义主题指南
├── dist/                      # 打包产物（.gitignore）
└── scripts/
    ├── bundle.sh              # .app / .dmg 打包脚本
    └── prepare_sprites.py     # webp→png 素材转换
```

### 通信流程

```
┌─────────┐         Unix Domain Socket        ┌──────────────────┐
│  bp CLI  │ ──── JSON + \n ────────────────▶ │  BuddyPulseApp   │
│          │ ◀──── statusResponse ─────────── │                  │
└─────────┘     /tmp/buddypulse-$UID.sock     │  AgentRegistry   │
                                               │       ↓          │
                                               │  BuildingScene / │
                                               │  OfficeGridView  │
                                               │       ↓          │
                                               │  ThemeManager →  │
                                               │  Geometric /     │
                                               │  SpriteAnimator  │
                                               └──────────────────┘
```

### 动画系统

帧动画使用 `CALayer.contentsRect` 技术：
1. 将整张 spritesheet 设为 `layer.contents`
2. 定时器按 12fps 推进帧索引
3. 每帧计算归一化的 `contentsRect` 只显示当前帧
4. `magnificationFilter = .nearest` 保持像素风锐利
5. 无可用素材时自动 fallback 到几何动画（脉冲圆形）

## 🧪 测试

```bash
swift test
# 43 tests, 0 failures
```

测试覆盖：
- `BPSharedTests` — AgentState 枚举、SocketMessage 编解码
- `BPCLITests` — SocketClient 连接
- `BPAppCoreTests` — AgentRegistry、HistoryStore、LogExporter、OfficeGridLayout、Settings、SpriteSheet

## 🗺️ 路线图

| 版本 | 状态 | 核心功能 |
|------|------|---------|
| v0.1 | ✅ | MVP — CLI + Socket + 格子间视图 |
| v0.2 | ✅ | 历史记录 + 设置面板 + 日志导出 |
| v0.3 | ✅ | 帧动画引擎 + 像素素材 + 视觉升级 |
| v0.3.2 | ✅ | Dock 图标 + 菜单栏 + 窗口比例锁定 |
| v1.0 | ✅ | 楼房场景 + 默认几何主题 + 主题系统 + .app 打包 |
| v1.0.1 | ✅ | 纯网格布局 + thinking/waiting 状态 + 资源瘦身 + session 机制 |
| v1.0.2 | ✅ | 去掉注册/反注册，upsert 自动兜底 + 简化 Rule（去掉可用性检测） |

## 📄 技术栈

- **语言**: Swift 5.9
- **UI**: AppKit + Core Animation（纯代码，无 SwiftUI/Storyboard）
- **通信**: POSIX Unix Domain Socket
- **存储**: SQLite3 (WAL 模式) + JSON
- **动画**: CALayer.contentsRect spritesheet
- **CLI**: swift-argument-parser
- **构建**: Swift Package Manager
- **最低系统**: macOS 13 Ventura

## 📝 License


