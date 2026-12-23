# CalculatorPlus

[![Platform](https://img.shields.io/badge/iOS-14.0%E2%80%9317.x-blue.svg)](https://github.com/GodDancing/calculatorPlus)
[![Jailbreak](https://img.shields.io/badge/Jailbreak-roothide%20%7C%20rootless-orange.svg)](https://github.com/GodDancing/calculatorPlus)
[![License](https://img.shields.io/badge/License-MIT%20(see%20NOTICE)-green.svg)](./NOTICE)

将 **CalculatorHistory**（计算历史记录）与 **CalculatorConverter**（单位/汇率换算）整合为单个越狱插件，修复已知崩溃、卡顿与兼容性问题，并提供独立设置面板与多汇率源支持。

## 功能特性

- **历史记录**：记录计算公式与结果，支持点击回填、侧滑/长按复制公式或结果、删除单条或全部清空。
- **单位与汇率换算**：支持系统 `Calculate.framework` 内置全部单位分类与货币换算，支持双向切换、搜索，以及在单位选择列表中左滑「收藏 / 取消收藏」（按分类独立置顶）。
- **独立设置面板**（系统设置 → CalculatorPlus）：
  - 独立开关：历史记录 / 单位换算
  - 历史记录自动清除开关（默认关闭）与手动输入保留天数（默认 30 天）
  - 汇率数据源下拉框（异步拉取 + 本地缓存 + 失败回退）：
    1. `exchangerate.fun`（默认，每小时更新）
    2. `open.er-api.com`（每日更新）
    3. `Frankfurter (ECB)`（欧洲央行，工作日更新）
    4. `Apple 原生 CurrencyCache`
    5. `自定义 API URL`（兼容包含 `rates` 或 `conversion_rates` 的 JSON）
  - 底部手动切换语言：跟随系统 / 简体中文 / English（实时热切换历史界面、16 个单位分类与 346 条单位名称/简称，支持中英文双语搜索）
- **旧数据兼容迁移**：首次启动自动尝试从计算器原 `standardUserDefaults` 导入 `CHEquations` / `CHDates` 及原换算单位配置。

## 已修复问题

- **修复打开计算器动画丢失（变为渐入）**：移除原 `DisplayView didMoveToSuperview` 中同步初始化 `CCUnitDataProvider` 与主线程阻塞调用 `[CurrencyCache refresh]`，改为点击换算按钮时懒加载，并全程异步拉取汇率。
- **修复 Dopamine-roothide 路径与崩溃**：统一封装 `jbroot` / `ROOT_PATH_NS` 路径宏，资源包合并为 `CalculatorPlus.bundle`；对 `dlopen`、`dlsym`、`objc_getClass` 与 `MSHookFunction` 增加空指针保护。
- **修复双插件导航栏冲突**：合并重复的 `DisplayView` Hook 与 `%property`，统一管理左侧历史按钮与右侧换算按钮。
- **修复历史记录格式化与交互崩溃**：
  - 增加 `expr` / `answer` 空指针与 `=`、`>>` 边界检查，防止 `NSRangeException` 越界崩溃。
  - 修复正则按旧字符串重复匹配替换导致的重复数字错乱。
  - 修复 `CalculatorHistoryViewController` 侧滑复制未调用 `completionHandler` 与下标越界问题。
- **修复包配置与过滤**：`CalculatorPlus.plist` 统一使用小写 `com.apple.calculator`；`INSTALL_TARGET_PROCESSES` 修正为 `Calculator`；修复合并后的 `bridgedInit` 符号冲突与 64 位 `NSInteger` 类型编码（`q`）。
- **优化按钮点击响应与启动流畅度**：在后台线程预热单位数据、汇率缓存与历史记录；改用原生 `UIBarButtonItem` 并关闭 `DisplayView` 手势的 `delaysTouchesBegan/Ended`，消除顶部按钮松手后约 350ms 的双击等待延迟；复用换算面板视图避免重复创建。
- **修复安装后设置项首次不显示**：新增 `DEBIAN/postinst` 安装后自动重启 `Preferences` 与 `Calculator`，安装完毕即可在系统设置中直接看到 `CalculatorPlus` 入口。
- **改进汇率精度与提示**：根据数值大小自适应小数位（2～6 位），避免小额货币被四舍五入为 `0.00` 或 `0.01`；底部栏显示实际数据源与更新时间。

## 支持环境

- **越狱方案**：`roothide`（默认构建）、`rootless`（架构与路径已兼容，放弃 `rootful`）
- **系统版本**：iOS 14.0 – 16.x（兼顾 iOS 17）
- **依赖**：`mobilesubstrate`、`preferenceloader`

## 冲突说明

本插件与以下原插件存在 Hook 冲突（`control` 已声明 `Conflicts`，请先手动卸载）：

- `com.fiore.calculatorhistory`（CalculatorHistory）
- `com.fiore.calculatorconverter`（CalculatorConverter）

## 数据存储位置

- **roothide**：
  - 数据与缓存：`jbroot("/var/mobile/Library/Application Support/CalculatorPlus/")`
  - 设置文件：`jbroot("/var/mobile/Library/Preferences/com.goddancing.calculatorplus.plist")`
- **rootless**：对应 `ROOT_PATH_NS` 路径。

## 编译

```bash
# 设置 THEOS 路径（如未在 shell 环境变量中配置）
export THEOS=/path/to/theos

# roothide（默认）
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=roothide

# rootless
make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME=rootless
```

产物位于 `packages/` 目录，使用 `ldid -S` 签名。

## 致谢与协议边界

本项目基于 Donato Fiore（`donato-fiore`）公开的两个项目进行整合与问题修复：

- [CalculatorHistory](https://github.com/donato-fiore/CalculatorHistory)
- [CalculatorConverter](https://github.com/donato-fiore/CalculatorConverter)

**协议说明**：根目录 `LICENSE`（MIT）**仅适用于 GodDancing 原创与修复部分**。继承自上述两个无协议上游仓库的代码与资源不适用该 MIT 授权，详见 `NOTICE`。
