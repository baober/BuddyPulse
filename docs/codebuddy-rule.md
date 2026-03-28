# CodeBuddy Rule — BuddyPulse 状态上报

> 本文档与 `.codebuddy/rules/buddypulse-status.mdc` 内容一致。
> 将该 `.mdc` 文件复制到任意项目的 `.codebuddy/rules/` 目录下，AI Agent 即可自动上报状态。

---

> **全局约定**：所有 `bp` 命令一律追加 `2>/dev/null || true`，后文不再重复标注。

## 1. 状态上报（核心）

在发起 tool call **之前**，先执行对应的 `bp <state>` 命令。**每次上报都必须携带 `--model`**，系统会自动完成注册。

```
bp <state> "描述信息" --model "{LLM简称}"
```

| 即将调用的 tool | 状态 |
|----------------|------|
| `read_file` / `search_content` / `codebase_search` / `search_file` / `list_dir` | `researching` |
| `replace_in_file` / `write_to_file` / `delete_file` | `writing` |
| `execute_command`（编译/测试/脚本） | `executing` |
| `execute_command`（git 操作） | `syncing` |
| 长时间推理（extended thinking） | `thinking` |
| 等待用户确认 | `waiting` |

**参数说明**：

- `--model` **必填**，基于当前的 LLM model，进行一定的简化。
常用的简化值：`claude4.6` · `gpt4o` · `gemini2.5` · `kimi-k2.5` · `glm5` · `minimax-m2.7` · `deepseek-r1`，不确定填 `unknown`

## 2. 任务完成（回复前必须执行）

即将回复用户、且**不再调用任何 tool** 时：

```
bp finish "简述完成了什么" --model "{LLM简称}"
```

> BuddyPulse 会根据设置中的"离线超时"自动将不活跃的 Agent 标记为离线并移除，Agent 无需手动反注册。

## 3. 辅助命令

### bp say — 进度更新

同一状态持续较久时，更新显示消息（不切换状态）：`bp say "进度描述"`

**不要用 `bp say` 替代状态切换**。

### bp error — 错误上报

`bp error "简述错误" --model "{LLM简称}"`

恢复后立即上报下一个工作状态，无需显式退出 error。

## 📋 检查清单

> 每次回复前扫一遍：

```
✅ 调 tool 前 → bp <state>（状态变才发，必带 --model）
✅ 回复前无 tool → bp finish
✅ 遇错 → bp error → 恢复后切回工作状态
```
