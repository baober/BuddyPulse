# 🎨 BuddyPulse 自定义主题指南

BuddyPulse 支持通过主题包替换默认的视觉风格。你可以只放一张背景图，也可以完整定义颜色、精灵动画、布局参数。

## 快速开始

最简单的方式——只换一张背景图：

```bash
mkdir -p ~/Library/Application\ Support/BuddyPulse/themes/my-theme
cp 你的背景图.png ~/Library/Application\ Support/BuddyPulse/themes/my-theme/background.png
```

重启 BuddyPulse 后在设置中选择 `my-theme` 即可。

## 主题目录结构

```
~/Library/Application Support/BuddyPulse/themes/
└── my-theme/                     ← 主题名 = 目录名
    ├── theme.json                ← 配置文件（可选）
    ├── background.png            ← 背景图片（可选）
    ├── room.png                  ← 格子/房间背景图（可选）
    ├── working-grid.png          ← 工作状态精灵表（可选）
    ├── idle.png                  ← 待命状态精灵（可选）
    ├── error-grid.png            ← 错误状态精灵表（可选）
    └── sync-grid.png             ← 同步状态精灵表（可选）
```

> 💡 **`theme.json` 不是必须的。** 如果只放图片文件，BuddyPulse 会自动识别并使用默认配色和布局。

## 素材清单

### 1. 背景图片

替换默认的天空+建筑+地面渐变绘制。

| 属性 | 要求 |
|------|------|
| 文件名 | `background.png` 或 `bg.png`（也支持 `.jpg`） |
| 推荐尺寸 | **640×800 px** 或更大 |
| 宽高比 | **4:5**（窗口锁定宽高比） |
| 格式 | PNG（推荐，支持透明）或 JPG |

#### 生成背景图的 AI Prompt

**中文 Prompt：**

> 为 macOS 桌面应用设计一张背景图。画面是一栋夜间办公楼的正面，3列×3行窗户网格。要求：尺寸 640×800 像素，宽高比 4:5；深色背景（深蓝或深灰）；建筑主体居中，上方留出天空区域（约12%高度），下方留出地面区域（约10%高度）；窗户区域要留空或半透明，因为应用会在上面叠加动态内容；风格可以是像素风、扁平插画或写实渲染。导出为 PNG 格式，透明背景更佳。

**English Prompt：**

> Design a background image for a macOS desktop app. The scene shows the front facade of an office building at night with a 3×3 window grid. Requirements: 640×800 pixels (4:5 aspect ratio); dark background (deep blue or dark gray); building centered, with sky area at top (~12% height) and ground area at bottom (~10% height); window areas should be left empty or semi-transparent as the app overlays dynamic content on them; style can be pixel art, flat illustration, or realistic render. Export as PNG, transparent background preferred.

---

### 2. 格子背景图（Room Cell Background）

每个 Agent 格子（房间）的背景图。当主题只定义了全局背景图时，格子区域可能因为透明而导致文字难以辨认。通过提供格子背景图，可以为每个房间添加半透明面板效果，既展示全局背景又保证文字可读。

| 属性 | 要求 |
|------|------|
| 文件名 | `room.png` / `room-bg.png` / `cell.png` / `cell-bg.png` / `panel.png`（任选一个） |
| 推荐尺寸 | **160×160 px** 或按 4:5 比例 |
| 格式 | PNG（推荐，支持半透明效果） |
| 风格建议 | 半透明深色面板，带圆角和微弱边框光泽 |

> 💡 **不需要 `theme.json`。** 只要把图片放在主题目录，App 会按上述文件名自动扫描。如果需要指定缩放模式，可在 `theme.json` 的 `room.backgroundImage` 字段配置。

#### 生成格子背景图的 AI Prompt

**中文 Prompt：**

> 为 macOS 桌面应用设计一个 UI 面板背景贴图。要求：尺寸 160×160 像素；像素风或扁平风格；深色半透明背景（约 70-80% 不透明度）；圆角矩形，角半径约 8px；边缘有微弱的高光/边框，增加层次感；整体暗色调，方便白色文字叠加显示。导出为 PNG 格式，保留 Alpha 通道。

**English Prompt：**

> Design a UI panel background tile for a macOS desktop app. Requirements: 160×160 pixels; pixel-art or flat style; dark semi-transparent background (~70-80% opacity); rounded rectangle with ~8px corner radius; subtle highlight/border on edges for depth; overall dark tone so white text overlaid is legible. Export as PNG with alpha channel.

---

### 3. 精灵表动画（Sprite Sheet）

精灵表是把多帧动画排列在一张大图上的格式。每个状态可以有独立的精灵表。

```
┌──────┬──────┬──────┐
│ 帧1  │ 帧2  │ 帧3  │  ← 每帧 frameWidth × frameHeight
├──────┼──────┼──────┤
│ 帧4  │ 帧5  │ 帧6  │
├──────┼──────┼──────┤
│ 帧7  │ 帧8  │      │  ← 最后一行可以不满
└──────┴──────┴──────┘
```

#### 通用制作规则

- 📐 **所有帧等大**，紧密排列，帧间**无间距**
- 🎨 像素风素材请用**最近邻缩放**（App 自动用 `.nearest` 滤镜保持像素锐利）
- 📏 帧尺寸在 `theme.json` 的 `sprites` 中声明（或使用默认值）
- 🎞️ 推荐帧率 **8-15 fps**
- 🔢 总帧数 = 行数 × 列数（最后一行可以不满）
- 🖼️ 格式：**PNG**，RGBA（支持透明背景）
- 💾 单张建议 **< 5MB**

#### 各状态精灵表规格

| 状态 | 文件名 | 默认帧尺寸 | 说明 |
|------|--------|-----------|------|
| **working** | `working-grid.png` | 230×144 px | 写代码 / 搜索 / 执行时播放 |
| **idle** | `idle.png` | 230×144 px | 待命（可以是单帧静态图） |
| **error** | `error-grid.png` | 180×180 px | 出错时播放 |
| **sync** | `sync-grid.png` | 256×256 px | 同步/git 操作时播放 |

> 💡 不提供某个状态的精灵表时，App 会自动使用**几何动画**（脉冲圆球）作为 fallback。

#### 生成精灵表的 AI Prompt

**中文 Prompt（以 working 状态为例）：**

> 为一个 macOS 状态监控应用设计像素风精灵表动画。角色是一只坐在办公椅上打字的小猫。要求：每帧尺寸 230×144 像素；总帧数约 24-48 帧；排列为网格（如 6列×4行=24帧 或 8列×6行=48帧）；帧间无间距，紧密排列；透明背景（PNG，RGBA）；像素风格，色彩鲜明；动作循环流畅。整张精灵表导出为一张 PNG 图片。

**English Prompt (working state example)：**

> Design a pixel-art sprite sheet animation for a macOS status monitor app. The character is a small cat sitting in an office chair, typing. Requirements: each frame is 230×144 pixels; approximately 24-48 total frames; arranged in a grid (e.g., 6 columns × 4 rows = 24 frames, or 8 columns × 6 rows = 48 frames); frames tightly packed with NO gaps between them; transparent background (PNG, RGBA); pixel art style with vibrant colors; smooth looping animation. Export the entire sprite sheet as a single PNG image.

---

### 4. App 图标（可选）

| 属性 | 要求 |
|------|------|
| 尺寸 | **1024×1024 px** |
| 格式 | PNG |
| 风格 | macOS Big Sur 风格圆角方形 |

#### 生成 App 图标的 AI Prompt

**中文 Prompt：**

> 为一个名为 BuddyPulse（搭脉）的 macOS 应用设计图标。这是一个 AI 编码助手状态监控工具，视觉主题是像素风办公楼。要求：1024×1024 像素；macOS Big Sur 风格圆角方形；深色背景上的小型办公楼，窗户透出暖色灯光；整体风格专业但有趣。导出为 PNG 格式。

**English Prompt：**

> Design an app icon for a macOS app called BuddyPulse. It's an AI coding agent status monitor with a pixel-art office building theme. Requirements: 1024×1024 pixels; macOS Big Sur style rounded square; a small office building on a dark background with warm glowing windows; professional yet playful style. Export as PNG.

---

## theme.json 完整参考

> ⚠️ `theme.json` 是**可选的**。只有需要自定义颜色、布局参数或精灵帧尺寸时才需要它。

```json
{
  "name": "My Theme",
  "version": "1.0",
  "author": "Your Name",
  "description": "主题描述",

  "colors": {
    "skyTop":       "#141A38",
    "skyBottom":    "#263366",
    "building":     "#3A3A4A",
    "buildingLight":"#474759",
    "windowFrame":  "#59596B",
    "windowEmpty":  "#2E2E3D",
    "ground":       "#262930",
    "groundLight":  "#383B42",
    "roofSign":     "#E6D9B3",
    "star":         "#FFFFD9CC",

    "idle":         "#8E8E93",
    "writing":      "#30D158",
    "researching":  "#007AFF",
    "executing":    "#FF9500",
    "syncing":      "#AF52DE",
    "error":        "#FF3B30"
  },

  "background": {
    "image": "background.png",
    "scaleMode": "aspectFill"
  },

  "room": {
    "padding": 8,
    "cornerRadius": 6,
    "borderWidth": 1,
    "backgroundAlpha": 0.85,
    "backgroundImage": "room.png",
    "backgroundScaleMode": "stretch"
  },

  "sprites": {
    "working": {
      "file": "working-grid.png",
      "frameWidth": 230,
      "frameHeight": 144,
      "fps": 12
    },
    "idle": {
      "file": "idle.png",
      "frameWidth": 230,
      "frameHeight": 144,
      "fps": 1
    },
    "error": {
      "file": "error-grid.png",
      "frameWidth": 180,
      "frameHeight": 180,
      "fps": 12
    },
    "sync": {
      "file": "sync-grid.png",
      "frameWidth": 256,
      "frameHeight": 256,
      "fps": 12
    }
  }
}
```

### 字段说明

| 字段 | 必须 | 说明 |
|------|------|------|
| `name` | ✅ | 主题显示名称 |
| `version` | ✅ | 版本号 |
| `author` | ❌ | 作者 |
| `description` | ❌ | 描述 |
| `colors` | ❌ | 颜色覆盖，键为颜色名，值为 `#RRGGBB` 或 `#RRGGBBAA` |
| `background.image` | ❌ | 背景图片文件名（相对于主题目录） |
| `background.scaleMode` | ❌ | `"aspectFill"` 或 `"aspectFit"`，默认 `aspectFill` |
| `room.padding` | ❌ | 房间内边距，默认 8 |
| `room.cornerRadius` | ❌ | 房间圆角，默认 6 |
| `room.borderWidth` | ❌ | 房间边框宽度，默认 1 |
| `room.backgroundAlpha` | ❌ | 房间背景透明度，默认 0.85 |
| `room.backgroundImage` | ❌ | 房间格子背景图文件名（相对于主题目录） |
| `room.backgroundScaleMode` | ❌ | `"stretch"` / `"aspectFill"` / `"aspectFit"`，默认 `stretch` |
| `sprites.<state>.file` | ❌ | 精灵表文件名 |
| `sprites.<state>.frameWidth` | ❌ | 单帧宽度（像素） |
| `sprites.<state>.frameHeight` | ❌ | 单帧高度（像素） |
| `sprites.<state>.fps` | ❌ | 播放帧率，默认 12 |

### 颜色键一览

| 键 | 用途 | 默认值 |
|---|------|--------|
| `skyTop` | 天空渐变顶部 | 深海军蓝 `#141A38` |
| `skyBottom` | 天空渐变底部 | 中蓝 `#263366` |
| `building` | 建筑主体 | `#3A3A4A` |
| `buildingLight` | 建筑顶条 | `#474759` |
| `windowFrame` | 窗框 | `#59596B` |
| `windowEmpty` | 空窗户 | `#2E2E3D` |
| `ground` | 地面深色 | `#262930` |
| `groundLight` | 地面浅色 | `#383B42` |
| `roofSign` | 屋顶招牌 | `#E6D9B3` |
| `star` | 星星 | `#FFFFD9CC` |
| `idle` | 待命状态色 | 系统灰 |
| `writing` | 编码状态色 | 系统绿 |
| `researching` | 探索状态色 | 系统蓝 |
| `executing` | 执行状态色 | 系统橙 |
| `syncing` | 同步状态色 | 系统紫 |
| `error` | 异常状态色 | 系统红 |

## 主题示例

### 示例 1：纯背景图主题（最简）

```
themes/
└── night-city/
    └── background.png       ← 640×800, 一张赛博朋克风夜景
```

无需 `theme.json`，App 自动识别。

### 示例 2：换色主题

```
themes/
└── warm-sunset/
    └── theme.json
```

```json
{
  "name": "Warm Sunset",
  "version": "1.0",
  "colors": {
    "skyTop": "#1A0A2E",
    "skyBottom": "#D4536B",
    "building": "#2D1B3D",
    "ground": "#1A0A1E",
    "groundLight": "#2D1B3D",
    "roofSign": "#FFD700"
  }
}
```

只覆盖你想改的颜色，其余保持默认。

### 示例 3：完整自定义主题

```
themes/
└── pixel-cats/
    ├── theme.json
    ├── background.png
    ├── working-grid.png
    ├── idle.png
    ├── error-grid.png
    └── sync-grid.png
```

完整 `theme.json` 参考上方模板。
