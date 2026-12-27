<p align="center">
  <img src="Sources/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="FuckWeChat" width="112" height="112">
</p>

<h1 align="center">FuckWeChat</h1>

<p align="center">
  基于 <a href="https://github.com/huami1314/WCLab">WCLab</a> 深度重构与扩展的 iOS 微信配置定制工具（独立 Bundle ID：<code>com.yuesaki.fuckwechat</code>，可与原版并存）。
</p>

---

## 核心增强特性

- **内置 466 项微信 8.0.81 扩展实验清单（28 个模块）**：整合 [`AllenJhon/wclab-config`](https://github.com/AllenJhon/wclab-config) 全量开关，补齐 4 语分类标题与风险分级（`精选推荐 44` / `按需开启 318` / `待验证 37` / `保持原状 67`）。
- **独立实验探索库 & Bento 仪表盘 UI**：5 栏现代界面，支持跨 466 项全局实时搜索（名称 / 描述 / `clicfg_` 键名）、多维筛选胶囊与双列模块卡片。
- **底层开关回写与严格匹配修复**：
  - 修复枚举值（如 `2` 代表隐藏/关闭）被误判为开启的问题；
  - 修复 `value = "0"` 反向开关无快照关闭时无法回写 `1` 的问题；
  - 批量整包写入默认自动排除 67 项「建议保持原状」诊断项，支持一键「仅打包精选推荐（44 项）」；
  - 非 `clicfg_` 驼峰键支持一键联动同步至 `dynacfg.xml` / `DynaCfg_split.archive`。
- **全模块一键恢复原始配置**：
  - **防污染永久基线**：首次检测到未加锁、无合成项、无修改记录时自动固化原始基线；
  - **双模式恢复**：支持「撤销已记录修改」（内存单次批量回滚）与「彻底重置回官方状态」（针对安装/重装前已被修改的情况，自动备份后解锁并清空 `mmexpt` 交由微信冷启动联网重拉官方灰度表）；
  - 覆盖 **灰度实验、`+` 号菜单与动态配置、聊天彩蛋、启动图、通知提示音** 五大模块（向下兼容原版 WCLab 与 GestaltX 留存的容器内 `.bak` 原文件）。

## 构建

需要 Xcode、[XcodeGen](https://github.com/yonaskolb/XcodeGen) 和 [ldid](https://github.com/ProcursusTeam/ldid)：

```sh
.github/scripts/build-ipa.sh
```

输出产物：
- `build/FuckWeChat_<版本>.ipa`（ad-hoc 签名 + `group.com.yuesaki.fuckwechat`，侧载安装，默认走无需 App Group 的 `hotd0g` 通道）
- `build/FuckWeChat_<版本>.tipa`（`ldid` 伪签 `no-sandbox` 直通权限，TrollStore 巨魔直装）

## 致谢与许可证

- 上游核心工程：[huami1314/WCLab](https://github.com/huami1314/WCLab)（GPL-3.0）
- 扩展清单研究：[AllenJhon/wclab-config](https://github.com/AllenJhon/wclab-config)
- 沙盒通道研究：[lostfnm/hotd0g](https://github.com/lostfnm/hotd0g)、[rooootdev/blobswap](https://github.com/rooootdev/blobswap)、[forcequitOS/worse_query](https://github.com/forcequitOS/worse_query)

本项目遵循 [GNU GPL v3](LICENSE) 开源协议。修改前请彻底退出微信后台并做好数据备份。
