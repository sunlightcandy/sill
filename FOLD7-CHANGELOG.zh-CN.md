# Fold7 版本记录

简体中文 · [English](FOLD7-CHANGELOG.en.md)

## macOS 测试版

### 0.7.0（构建 7）

固定尺寸窗口按原大小移入虚拟屏，退出时仅恢复位置。移入失败后保持实体屏串流，旋转和缩放不再反复触发移窗，可重新选窗或点 Fit 重试。

### 0.7.0（构建 6）

辅助功能接口确认尺寸变化后，最多等一秒让窗口服务器更新，再按实际尺寸采集。记录目标、辅助功能回读、实际尺寸及超时状态，不重复写入尺寸。

### 0.7.0（构建 5）

安卓和 iPhone 共用虚拟屏窗口适配流程。先确认窗口移入，再设置目标尺寸并校正位置。安卓可点 Fit 重新适配当前窗口。

### 0.7.0（构建 3）

将窗口旋转适配修复移植到 0.7.0 时代的 Sill 源码，保留原 Fold7 测试版的应用标识。测试应用显示为 Sill for Fold7。 [查看对应提交](https://github.com/sunlightcandy/sill/commit/ed2c8d638618ca8ed173a083c6b28b16ce67bb95)

### 0.6.2（构建 2）

修正 Finder 在虚拟显示器上的适配，调整窗口摆放时避免改写全屏窗口的边框。 [查看对应提交](https://github.com/sunlightcandy/sill/commit/63369366dee61e10690f686bf04ce707b87b563c)

### 0.6.2（构建 1）

在横竖屏切换后重试未生效的窗口尺寸调整，并为 Fold7 测试版使用独立的应用标识。 [查看对应提交](https://github.com/sunlightcandy/sill/commit/8e2298c748f2f062aac99d2a8dedfb7873661508)
