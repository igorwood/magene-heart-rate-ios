# Cardino · Magene 心率带实时心率检测软件（iPhone）

把 Magene H603 心率胸带的读数变成**可回看、可分析、可导出**的数据。
SwiftUI + CoreBluetooth 自研，不依赖厂商 SDK。

![三页设计稿](Docs/ui-mock.png)

## 功能

- **实时心率**：订阅标准心率服务 `0x180D / 0x2A37`，1 Hz 刷新，96 pt 大数字 + 心跳动画
- **传感器电量**：读标准电池服务 `0x180F / 0x2A19`，连接即读、每 5 分钟刷新，绿/橙/红三档
- **持续记录**：锁屏、切 App 继续采集（`UIBackgroundModes: bluetooth-central`），每 20 秒落盘草稿，被系统回收后可“继续记录”
- **历史与曲线**：按天分组，Swift Charts 渐变面积图，心率区间 Z1–Z5，HRV（rMSSD）
- **导出**：详情页导出单条；历史页**按日期范围批量导出**（今天 / 7 天 / 30 天 / 全部 / 自定义），CSV 可直接用 Excel / Numbers 打开
- **界面**：Apple「健康」风格，按 iPhone 16e（390 × 844 pt）设计，深色模式自适应

## 后台记录怎么工作

点「开始记录」后：

- **锁屏 / 切到其他 App**：继续每秒记录（后台蓝牙模式 + 胸带持续通知），每 20 秒落盘一次草稿。
- **被系统内存回收**：重新打开会提示「上次记录被中断，可以接着录」→ 继续记录 / 保存到历史 / 丢弃。
- **用户上滑强杀**：记录停止（iOS 机制，任何 App 都一样），最多丢最后 20 秒。

想要“赛事级”更强后台（长距离骑行/马拉松、顺带写入 Apple「健康」），可接 `HKWorkoutSession`（见 `Docs/设计方案.md` 6.4）。

## 安装到 iPhone

前置（只需一次）：iPhone 打开 **设置 → 隐私与安全性 → 开发者模式**，按提示重启并确认；用数据线连 Mac，手机上点“信任”。

**方式 A：脚本**

```bash
cp Scripts/local.env.example Scripts/local.env
# 填入你的 TEAM_ID 与 BUNDLE_ID（Xcode → Settings → Accounts 可看到 Team ID）
bash Scripts/install.sh
```

脚本会：找设备 → 检查开发者模式 → 编译签名（首次自动创建开发证书，macOS 可能弹钥匙串授权，点**始终允许**）→ 安装 → 启动。

**方式 B：Xcode**

1. `open Cardino.xcodeproj`
2. 选中项目 → **Signing & Capabilities** → Team 选你的 Apple ID；Bundle ID 改成唯一值（默认占位是 `com.example.cardino`）
3. 顶部设备选你的 iPhone → `Cmd+R`

装好后若提示“未受信任的开发者”：手机 **设置 → 通用 → VPN 与设备管理 → 开发者 App → 信任**。

免费账号签名 **7 天过期**，到期重跑脚本即可，App 数据与历史记录保留。

## 工程结构

| 目录 | 说明 |
|------|------|
| Cardino/Bluetooth | CoreBluetooth 连接、0x2A37 解析、电量读取、断线重连 |
| Cardino/ViewModels | RecorderModel 单一状态源（连接 / 采样 / 录制 / 草稿） |
| Cardino/Store | JSON 会话存储、CSV 导出 |
| Cardino/Views | 实时、历史、详情、设置、图表、主题 |
| Cardino/Models | 采样、会话、心率区间与统计 |
| Tests | 解析器单元测试（直接用 swiftc 跑，无需 XCTest 目标） |
| Docs | [设计方案](Docs/设计方案.md)、[项目总结报告](Docs/项目总结报告.md)、iPhone 16e 设计稿 |

## 解析器测试

```bash
xcrun swiftc -module-cache-path .cache -o .build/parser-tests \
  Tests/HeartRatePacketParserTests.swift Cardino/Bluetooth/HeartRatePacketParser.swift
.build/parser-tests
```

## 关于本仓库

- 示例设备编号、Bundle ID、Team ID 均为占位符，请替换成你自己的
- 个人签名参数放在 `Scripts/local.env`（已 gitignore），不会进入版本库
- 所有心率数据仅保存在 iPhone 本地沙盒，不上传任何服务器
- 本项目用于个人训练记录，**不作医疗诊断依据**

## License

MIT
