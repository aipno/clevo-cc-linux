# 支持矩阵与发行版适配

本文说明 `clevo-cc-linux` 在哪些系统上可运行、依赖什么、以及不同发行版/桌面
需要额外做什么。结论先行：**用户态（clevod/CLI/UI）跨发行版；内核驱动跨内核
但只保证本机型；PolicyKit 认证代理由桌面决定，不是项目依赖。**

## 1. 组件与可移植性

| 组件 | 依赖 | 跨发行版？ |
|---|---|---|
| `clevo-proto` | 无（纯 Rust，零依赖） | ✅ 任意平台，可 `cargo test` |
| `clevo-transport` | Mock 无依赖；`acpi_call`/driver 需 Linux | ✅ 任意 Linux |
| `clevo-cc-cli` | D-Bus（zbus） | ✅ 任何有 D-Bus 的 Linux |
| `clevod` | systemd + D-Bus + polkit | ✅ 任何有 systemd/polkit 的 Linux |
| `ui-qt/`（C++/Qt 6） | Qt Quick / QML、D-Bus | ✅ 主流发行版 |
| `kernel/clevo-cc` | Linux 内核 ACPI 子系统 | ✅ 跨内核可编；**协议只保证 P15 23** |

## 2. 支持等级

| 等级 | 含义 |
|---|---|
| **A · 已验证** | 真机跑通并出文档：本机 COLORFUL P15 23 + CachyOS（Arch 系） |
| **B · 应当可用** | 依赖都是通用的，理论上可用，未真机验证（其他 Arch/Debian/Fedora 等） |
| **C · 需移植** | 不同机型/模具的 `_DSM` 协议不同，需重新按 DSDT 校对 |

**机型**：目前唯一 A 级机型是 **COLORFUL P15 23**（Clevo 模具，INSYDE BIOS）。
其他同代 Clevo 机型大概率可用，但命令号/曲线偏移/能力位必须以本机 DSDT 为准
（见 `hardware-notes.md`）。

### 2.1 功能验证状态（COLORFUL P15 23）

以下区分真机验证、离线测试和待验收项目；截至 2026-10-11，详细证据与偏移见
[hardware-notes.md](hardware-notes.md)。

| 功能 | 状态 | 验证方式 |
|---|---|---|
| 风扇转速（CPU / GPU1） | ✅ 已验证 | 与 `sensors` 的 `fan1`/`fan2` 逐字吻合 |
| CPU / GPU 温度 | ✅ 已验证 | 负载时与 `sensors` 一致（87 = 87 °C） |
| 风扇曲线**读取** | ✅ 已验证 | 与出厂值一致 |
| 风扇曲线**写入** | ✅ 已验证 | 写入后读回 EC，只改中间两点；10 轮压测全过（`scripts/curve-test.sh`） |
| 曲线**经 daemon 写入**（含读回原样写回） | ✅ 已验证 | 端到端往返测试 + 真机写入（`curve_round_trips_through_the_daemon`） |
| **GPU1 曲线生效** | ✅ 已验证 | 改 GPU1 曲线后转速随之变化 |
| 风扇模式（auto/quiet/max/maxq/customize） | ✅ 已验证 | 转速随之变化，可逆 |
| 性能模式（0–3） | ✅ 已验证 | 四种模式均被固件接受 |
| PolicyKit 授权（含拒绝路径） | ✅ 已验证 | 无代理时正确拒绝，不误放行 |
| **跨重启持久化**（风扇/性能模式 + 曲线） | ✅ 已验证 | 关机重启后 daemon 重放，EC 从出厂值被改写为保存值；`perf_mode` 同样恢复 |
| **出厂曲线快照** | ✅ 已验证 | 冷启动捕获值与本机原始出厂值逐点一致（含 gpu2 的 0,1%/0,2%）；热重启正确判为"未知"不误捕获 |
| 安装器：旧模块重载 | ✅ 已验证 | 真机 `install.sh` + `scripts/tests-install-*.sh` |
| 内核稳定性（写入路径） | ✅ 已验证 | 无 `BUG`/`Oops`/`usercopy_abort` |
| 键盘 RGB | ✅ 已验证，单区 RGB | 本机 `kb_type=6` 通过内核 `keyboard_rgb` 节点走命令 103；整块键盘共用一个 RGB 通道，静态红色已实测保持 35 秒不熄灭，EC 有效亮度范围确认是 `0..191`。无该节点时明确显示不可写，`048d:8910` 设备使用 USB HID |
| 电池状态 | 真机读取已验证 | BAT0 容量、状态、健康度、循环次数及外接电源可读；缺失字段显示未知 |
| 标准充电阈值 | 已实现；本机无标准接口 | 本机使用下列原生通道；提供标准 start/end threshold 的其他机型需单独真机验收 |
| 原生 FlexiCharger | 真机读写已验证 | 4/30、4/31 通道已通过 D-Bus 设置并回读启用 40–80% 窗口；当前未充电；完整充电周期及重启重放待验收。失败恢复已离线验证 |
| 桌面电源模式 | 内核 provider 读取已验证；桌面联动待验收 | 本机 `clevo-cc` provider 上报 performance 及四种 choices；四模式映射离线测试通过，KDE/GNOME 双向切换仍需按 `power.md` 验收 |
| 超频 | ❌ 不在二期范围 | 不提供频率或电压写入 |

> 2026-11-06 补充：COLORFUL P16 24 的固件 `kb_type=38`（`0x26`）也走同一
> RGB15 命令 103 路径；颜色、亮度、off/static、D-Bus 写入和重启重放已在
> P16 24 真机验证。详见 `hardware-notes.md` §15.1。
>
> 写入相关的语义细节（整表替换、read-modify-write、成功码 `0x14`）见
> `hardware-notes.md` §7.2；**写入实际存了什么**（只写中间两点、duty 单位、
> 部分通道）见 §7.4；sysfs 文本格式的读写差异见 §13.4；温度换算与偏移见 §10.4。

电池阈值的完整充电周期、重启恢复及 KDE 状态差异见 [power.md](power.md)。
桌面 UI 与仅驻留托盘的登录自启动见 [desktop-ui.md](desktop-ui.md) 和
[autostart.md](autostart.md)；安装排障先运行 `clevo-cc --transport dbus doctor`。

## 3. 系统依赖（按发行版）

### 3.1 用户态（clevod / CLI）

| 发行版 | 安装命令 |
|---|---|
| Arch / CachyOS | `sudo pacman -S --needed dbus polkit systemd-libs` |
| Debian / Ubuntu | `sudo apt install dbus polkitd libudev1` |
| Fedora / RHEL | `sudo dnf install dbus polkit` |
| openSUSE | `sudo zypper install dbus-1 polkit` |

### 3.2 内核驱动构建

需要目标内核的 headers/build 目录：

| 发行版 | 包 |
|---|---|
| Arch / CachyOS | `linux-headers`（或对应内核的 headers） |
| Debian / Ubuntu | `linux-headers-$(uname -r)` |
| Fedora | `kernel-devel` |
| openSUSE | `kernel-devel` |

本机内核用 **Clang + ThinLTO** 构建，因此编译需 `LLVM=1`：

```bash
make -C /usr/lib/modules/$(uname -r)/build M=$PWD LLVM=1
```

> 普通 GCC 内核无需 `LLVM=1`。`kernel/clevo-cc/Makefile` 会读目标内核的
> `CONFIG_CC_IS_CLANG` 自动选择，也可显式 `make LLVM=1` 覆盖（见 `install.md` §2）。

### 3.3 UI（C++ / Qt 6 + QML）

UI 从源码目录运行：`ui-qt/run.sh`。需要 C++17 编译器、CMake 和 Qt 6 开发包：

| 发行版 | 包 |
|---|---|
| Arch / CachyOS | `base-devel cmake qt6-base qt6-declarative` |
| Debian / Ubuntu | `build-essential cmake qt6-base-dev qt6-declarative-dev` |
| Fedora | `gcc-c++ cmake qt6-qtbase-devel qt6-qtdeclarative-devel` |

`run.sh` 首次运行会自动构建到 `ui-qt/build/`，之后直接启动。

> 托盘图标在 Linux 上依赖桌面环境的 StatusNotifier 宿主；KDE/GNOME 通常自带。
> 托盘菜单包含性能模式切换（`▶` 标记当前模式）、打开控制中心和退出，切换经
> daemon 的 PolicyKit 授权，无需打开窗口。
>
> **关闭窗口 = 回到托盘**：点标题栏的关闭按钮不会退出程序，托盘功能继续可用。
> 要真正退出，用托盘的 **退出**，或设置 → **应用程序** → **退出**。

## 4. PolicyKit 认证代理（由桌面决定）

`clevod` **只调用标准 PolicyKit**（`org.freedesktop.PolicyKit1.Authority`），
不绑定任何具体认证代理。是否弹窗、如何弹窗由用户当前桌面的代理负责。
**没有代理时不会误放行**：交互检查会等待，`clevod` 加了 60s 超时，超时按
"授权不可用"处理并回退为仅 root（见 `hardware-notes.md` §14）。

**支持范围：KDE Plasma 与 GNOME。** 其他桌面（Hyprland/Sway/MATE/XFCE/LXQt
等）不在支持范围内，可能可以工作但未经验证。

| 桌面 | polkit 认证代理 | 状态 |
|---|---|---|
| KDE Plasma | `polkit-kde-agent` | 支持 |
| GNOME | `polkit-gnome` 或桌面内建 | 支持 |
| 无桌面 / headless | —— | 用 root 运行，或安装 `clevo-cc-control` 组放行规则 |
| 其他桌面 | —— | 不在支持范围 |

> 代理属于桌面环境，不在项目打包范围内。`clevod` 只调用标准 PolicyKit，
> 弹窗由上述受支持桌面的代理负责；认证后是否跨调用缓存由代理决定。

## 5. 已知的发行版相关注意点

1. **内核编译器的 LTO**：Clang+ThinLTO 内核需 `LLVM=1`（Arch/CachyOS 常见）。
2. **udev 规则编号**：若给设备加 ACL，规则号须 < 73（`73-seat-late` 之前）。
3. **托盘是状态栏菜单**：Linux 的托盘不支持自绘弹窗，也**不向程序发送点击事件**
   （只有 Windows/macOS 会），因此托盘功能全部放在原生菜单里（性能模式子菜单 +
   打开控制中心 + 退出）。需要桌面环境的 StatusNotifier 宿主（KDE/GNOME 自带）。
4. **systemd 是默认假设**：`clevod` 的打包文件是 systemd unit；
   非 systemd 发行版需自行写服务脚本（代码本身不依赖 systemd）。

## 6. 分发与安装（S9，已完成）

- [x] **DKMS 打包**：`kernel/clevo-cc/dkms.conf` + 自动 Clang 检测，内核升级后自动重编。
- [x] **通用安装/卸载**：`packaging/install.sh` / `uninstall.sh`（发行版无关，可回滚、
      支持 `--dry-run`/`--purge`）。
- [x] **Arch/CachyOS**：`packaging/arch/PKGBUILD` + `clevo-cc-linux.install`。
- [x] **Debian/Ubuntu**：`packaging/debian/`（debhelper + `dh-sequence-dkms`，两个子包）。
- [x] **Fedora/openSUSE**：`packaging/rpm/clevo-cc-linux.spec`（`packaging/build-packages.sh rpm`）。
- [x] **udev 规则**：`packaging/udev/99-clevo-cc.rules`（`clevo-cc` 组，可选）。
- [x] **文档**：`docs/install.md`（安装/升级/卸载/排障）。

尚未做（二期）：

- [ ] 其他机型（C 级）的 DSDT 校对流程文档化。
