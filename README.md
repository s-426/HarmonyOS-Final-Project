# 寝安·宿舍联动台（SmartDormLab）

《鸿蒙高级应用开发工程师认证》期末大作业 · 主题三：联动实验室——智能宿舍自动化规则编排 App

## 项目简介

用「满足条件 → 执行设备动作」的方式编排智能宿舍。用户在页面上调整模拟环境（温度、湿度、光照），规则引擎按实际输入求值，驱动四类可控设备（书房灯、空调、加湿器、窗帘），并把触发条件、设备变化和执行顺序写入日志；规则与设备状态保存在本地，结束进程后重新打开仍能恢复。

## 已实现

- **规则引擎**：单条或两条条件（AND 组合）、按优先级降序执行、同设备冲突由高优先级占用、低优先级记 `conflict` 让位、设备已在目标状态记 `unchanged` 不重复下发
- **参数校验**：环境量程（温度 -10~50℃、湿度 0~100%、光照 0~2000lx）、阈值量程、设备 id 是否存在、档位 0~100
- **主页面交互**：三根环境滑杆 + 场景 A/B 一键切换、四类设备卡片、规则新增/编辑/启停/删除、按执行顺序着色的演练日志
- **Preferences 持久化**：规则、设备状态、日志三 key 落盘，杀进程重开自动恢复
- **存档编解码**：规则与设备的状态和 JSON 互转，解码时还原类实例（否则规则方法会丢）
- **需求说明书**：[docs/需求说明书.md](docs/需求说明书.md)
- **单元测试**：22 条用例、96 个断言，覆盖正常、边界、异常；模拟器实测 `Tests run: 22, Failure: 0, Error: 0`

## 运行截图

| 首页（滑杆 + 四类设备 + 规则列表） | 场景 A 演练后（命中 4 条、生效 3 条） |
|---|---|
| ![](docs/screenshots/01-首页.jpeg) | ![](docs/screenshots/02-演练后.jpeg) |

| 执行日志（顺序 / 命中条件 / 冲突让位） | 杀进程重开后的恢复 |
|---|---|
| ![](docs/screenshots/03-联动流水.jpeg) | ![](docs/screenshots/04-重启恢复.jpeg) |

架构图：![](docs/screenshots/架构图.png)

运行录屏：`docs/demo.mp4`（64 秒，模拟器实拍，无声）。演示顺序为：重置到默认规则 → 调整 Mock 环境（31℃ / 35% / 200lx）→ 新增一条规则并保存 → 执行演练（命中 4 条、生效 3 条，空调被优先级 9 的规则抢占）→ 下滑查看联动流水（第 2 条为「冲突让位」）→ 从最近任务划掉应用回到桌面 → 重新打开，设备档位（灯 80 / 空调 40 / 加湿器 50 / 窗帘 100）、6 条规则与执行记录均恢复。

## 开发环境

| 项 | 版本 |
|---|---|
| DevEco Studio | 5.0.13 |
| HarmonyOS SDK | 5.0.5 (API 17) |
| 模型 | Stage |
| 语言 | ArkTS / ArkUI |
| 测试框架 | @ohos/hypium 1.0.21 |

## 目录结构

```
entry/src/main/ets/
├─ model/
│  ├─ Models.ets          环境快照、设备、规则、执行日志
│  └─ RuleValidator.ets   环境与规则参数校验
├─ service/
│  ├─ RuleEngine.ets      规则求值、优先级、冲突、日志
│  ├─ RuleCodec.ets       规则/设备/日志存档编解码
│  └─ RuleStore.ets       Preferences 读写封装（load / persist）
└─ pages/
   └─ Index.ets           主页面（环境、设备、规则、日志四区）

entry/src/ohosTest/ets/test/
├─ List.test.ets          测试入口
├─ RuleEngine.test.ets    12 条
├─ RuleCodec.test.ets     5 条
└─ RuleValidator.test.ets 5 条
```

## 运行方法

1. 用 DevEco Studio 打开本工程，等待 Sync 完成；
2. 启动模拟器（API 17）或连接真机，点 Run；
3. 跑单元测试：右键 `entry/src/ohosTest/ets/test/List.test.ets` → Run；
4. 看覆盖率：右键同一目录 → More Run/Debug → Run with Coverage。

## 测试覆盖

| 文件 | 用例数 | 覆盖内容 |
|---|---|---|
| RuleEngine.test.ets | 12 | 单条件/双条件命中、优先级执行顺序、同设备冲突、阈值取等、停用规则、环境越界、非法阈值、设备不存在、场景A/B 联动 |
| RuleValidator.test.ets | 5 | 合法输入、量程端点与越界、重复设备编号、条件缺失、非法比较符、批量校验 |
| RuleCodec.test.ets | 5 | 规则与设备存档往返、还原后继续求值、非法 JSON、非数组存档 |

### 实测结果

在 API 17 模拟器上安装 `entry-ohosTest` 包后执行：

```
aa test -b com.shanyuanlu.myapplication -m entry_test -s unittest OpenHarmonyTestRunner -s timeout 60000
→ Tests run: 22, Failure: 0, Error: 0, Pass: 22, Ignore: 0
→ TestFinished-ResultCode: 0
```

### 一次完整演练的实际结果

「午休闷热」场景（31℃ / 35% / 200lx）、五条默认规则：命中 4 条、生效 3 条，顺序为 `ac-boost → humidify → ac-basic（conflict 让位）→ light`；设备终态为空调 40 档、加湿器 50 档、书房灯 80 档、窗帘不动。杀进程重开后，设备档位与日志保持上述状态。

## 仓库

- 地址：https://github.com/s-426/HarmonyOS-Final-Project
- 账号：s-426
