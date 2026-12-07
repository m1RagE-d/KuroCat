# KuroCat macOS Mods — Pomodoro Timer + Notes & To-Do

基于 [chanke17/KuroCat](https://github.com/chanke17/KuroCat) 的 macOS 轻量桌面扩展分支（`mod/timer-notes`）。所有扩展代码隔离在 [`Sources/Mods/`](Sources/Mods/)，不触碰原版渲染、物理与按键核心，方便随时同步官方更新。

## 功能概览

### 🍅 Pomodoro Timer（极简桌面番茄钟）
- 纯桌面悬浮胶囊，不占顶部菜单栏，支持 **3 种样式**（极简胶囊 / 超迷你模式 / 常显控制条）、**3 种位置**（吸附小猫上方 / 下方 / 自由悬浮）和 **3 种主题**（跟随系统 / 深色 / 浅色），全部可在 **⚙️ 设置… → 扩展** 中实时切换。
- 自定义专注时长（1–180 分钟）、休息时长（1–60 分钟）与循环轮次（1–12 轮），支持胶囊齿轮快捷弹窗（按住 `Shift` 点击 `±` 步进 5 分钟）。
- **独立提醒控制**：小猫头顶气泡开关、提示音色选择（关闭 / Glass / Purr / Pop / Ping / Hero + 实时试听）、独立音量滑块（0–100%）。

### 📝 Notes & To-Do（极简多便签 + 待办清单）
- **桌面快捷胶囊**：极简小按钮，**点一下展开、再点一下收起**，支持吸附小猫下方/上方或自由拖动，显示未完成待办角标。
- **跨所有桌面（Spaces）常驻**：点开后一直保持打开、关上后一直保持关闭，切换桌面或应用不消失；状态、位置、尺寸与数据跨重启自动保存。
- **多便签切换**：默认内置 `便签 1 / 2 / 3`（英文界面自动切换为 `Note 1 / 2 / 3`），点 `+` 新建更多，双击标签原地改名，右键或悬停 `×` 删除。
- **两种布局**：标签切换（最省面积）与上下分栏（同屏显示）；支持中英俄三语热切换与 `⌘C / ⌘V / ⌘X / ⌘A / ⌘Z`。
- 数据以纯 JSON 存储在 `~/Library/Application Support/KuroCat/mods/notes.json`。

## 一键同步官方更新并自动安装 Mod

以后官方发布新版 KuroCat 时，无需手动合并，直接运行下面任意一种方式即可自动完成 **拉取上游 → 合并 Mod → 编译 → 替换 `/Applications/KuroCat.app` → 重启**：

- **终端一条命令**：
  ```bash
  bash scripts/update-and-install-mod.sh
  ```
- **或访达双击**：打开 `scripts/Update-KuroCat-Mod.command`
- **常用参数**：
  - 仅重新编译安装本地改动（不拉上游）：`bash scripts/update-and-install-mod.sh --no-sync`
  - 同步官方更新并同步推送到你的 GitHub：`bash scripts/update-and-install-mod.sh --push`

## 首次本地编译小贴士

1. **避免每次重编译都重新授「输入监控」权限**：运行一次本地自签证书脚本即可永久复用：
   ```bash
   bash scripts/create-macos-signing-cert.sh
   ```
2. **可选：完整听歌戴耳机检测（Now Playing）**：安装 `cmake`（`brew install cmake`）后再运行构建脚本即可编入内置的 `MediaRemoteAdapter`；未安装时会自动跳过，不影响其他全部功能。
