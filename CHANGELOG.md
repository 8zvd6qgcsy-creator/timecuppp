# Changelog

格式参考 [Keep a Changelog](https://keepachangelog.com/zh-CN/1.1.0/)。

## [Unreleased]

### 修复

- **小组件与时间线同步**：`TCYearCupProvider.getSnapshot` 在预览模式下返回示例数据；`getTimeline` 改为按午夜翻页及未来 6 小时内事件起止边界调度刷新，避免跨日或结束状态滞后；`TCMediumEventWidget` 先过滤掉已结束事件再取前 3 项，防止过期计划占满卡片槽位；`TCWidgetEventRow` 对进行中事件启用 `Text(timerInterval:countsDown:)` 实时倒计时。
- **手势与遮罩穿透**：为 `CupGlassOverlay` 和 `BubbleLayer` 添加 `.allowsHitTesting(false)`，避免玻璃反光层拦截对水杯中 emoji 的点按/拖拽；`EventTokenLayer` 监听 `size` 变化、在 `onDisappear` 取消长按定时、仅在进入拖拽时触发一次 `beginDrag`，并移除 `handleTouchEnded` 与 `detail -> edit` 弹窗切换中的 `asyncAfter` 竞态。
- **数据与物理状态保护**：`EventStore.load()` 解码失败时先备份原数据再清空，避免后续写入直接覆盖用户数据；对齐物理引擎边距与水层 `18pt` 内边距；消除 `TimeHelper` 与 `EventEditorView` 中的强解包 `!`；限制事件图标为单字符 grapheme，防止撑破圆形徽章。

### 优化

- **补齐 README 声明的省电与渲染优化**：
  - `SharedAnimationClock` 监听低电量模式状态，在低电量模式下自动从 90fps 降至 30fps。
  - `MotionManager` 降至 30Hz 采样并加入 `0.008` 变化阈值过滤，支持引用计数式生命周期管理（`acquire`/`release`）。
  - `BubbleLayer` 从 20 个 `Circle` SwiftUI 子视图重构为单张 `Canvas` 绘制。
  - `EventStore.save()` 对 `WidgetCenter.shared.reloadAllTimelines()` 增加 1.2 秒防抖合并。
- **代码模块化与复用**：将原本 2,055 行的 `ContentView.swift` 拆分为 `Models.swift`、`Services.swift`、`CupViews.swift`、`EventViews.swift` 与 `ContentView.swift`；抽取 `WaterWaveMath` 消除双波形计算重复；`Haptics` 复用反馈生成器实例；补齐浮标、行内编辑按钮及年度水杯的 VoiceOver 无障碍标签。

### 测试

- 新增独立 Foundation 单元测试 `Tests/ModelTests.swift`，覆盖 `TimeEvent` 进度计算/百分比/状态文案与 `TimeHelper` 时长格式化逻辑。
- 更新 `.github/workflows/ci.yml`，在模拟器构建前自动编译并执行 `Tests/ModelTests.swift`。

### 文档

- 更新 `README.md`：补充单元测试运行方式与项目目录结构说明。
