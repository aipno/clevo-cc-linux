# Clevo Control Center · Qt 6 (C++ + QML)

本目录是项目的桌面 UI（C++ / Qt 6 + QML）。读取与写入只经过 `org.clevo.CC`
D-Bus 守护进程，PolicyKit、持久化和 EC 访问都不在 UI 进程里。

D-Bus 调用在独立的 `QThread` 中执行，PolicyKit 授权或慢速硬件读写不会冻结窗口。
QML 和翻译表都编译进 `clevo-cc-ui` 二进制，安装时不需要额外的运行时文件；
托盘图标使用系统主题。

界面使用 Qt Quick Controls 的 Fusion 风格和系统调色板，窗口、标签页、下拉框、
滑块、开关和对话框都是 Qt 原生控件；只有风扇曲线需要自绘。

## 构建与运行

依赖 C++17 编译器、CMake 和 Qt 6 开发包（Core / Gui / Widgets / Qml / Quick /
QuickControls2 / DBus / Network）：

```bash
# Arch / CachyOS
sudo pacman -S --needed base-devel cmake qt6-base qt6-declarative

# Debian / Ubuntu
sudo apt install build-essential cmake qt6-base-dev qt6-declarative-dev

# Fedora
sudo dnf install gcc-c++ cmake qt6-qtbase-devel qt6-qtdeclarative-devel
```

```bash
cd ui-qt
./run.sh                 # 首次运行会自动配置并构建，然后打开控制中心
./run.sh --tray          # 登录自启动时使用：只驻留托盘
```

也可以手动构建：

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
./build/clevo-cc-ui
```

## 页面

| 页面 | 内容 |
|---|---|
| 系统 | CPU/GPU 型号与占用、GPU 显存/频率/温度/功耗、核显利用率与频率、性能/风扇模式、内存与硬盘、风扇转速、屏幕亮度/音量 |
| 风扇 | 风扇模式（Auto / Quiet / MaxQ / Max / Customize）、自定义四段曲线（可拖拽两个端点、保存 / 还原配置 / 还原默认）、转速 |
| LED 键盘 | 模式、亮度、系统取色对话框、单区或多区颜色；显示固件与后端信息 |
| 电源与电池 | 外接电源、桌面电源模式、电池电量/健康度/循环次数、标准阈值和 FlexiCharger 原生档位 |

顶栏是原生标签页，右侧提供刷新、中英文切换和设置。底部状态栏显示守护进程状态、
数据新鲜度和错误信息。

固件没有可靠的当前模式查询，性能/风扇模式选择框显示 daemon 已知的最近一次值
（启动时来自已保存配置），无法确定时保持空白。选择框使用 `Binding` 跟随 daemon
数据，写入失败后不会停留在一个未生效的选项上。

GPU 详细指标优先读取 `nvidia-smi`；没有 NVIDIA 驱动时回退到 sysfs 和 daemon 上报的
EC 温度。

`nvidia-smi` 可用时，卡片下面额外列一行核显（笔记本面板所接的 Intel/AMD GPU），
名字按 sysfs 的 PCI 槽位匹配 `lspci`。Intel 核显没有非特权的占用计数器，利用率用
`rc6_residency_ms` 的两次采样差推算（`100 - RC6 时间/间隔`）；AMD 核显直接读
`gpu_busy_percent`。没有 `nvidia-smi` 时只有一张卡，不再重复列核显。

屏幕亮度优先通过 KDE/PowerDevil 的 D-Bus 接口读写（`org.kde.ScreenBrightness`，
旧版 Plasma 回退到 `org.kde.Solid.PowerManagement.Actions.BrightnessControl`）。
这样面板显示、托盘滑块、亮度键、“闲置变暗”和睡眠唤醒用的是同一份亮度值，
不会被 KWin 在唤醒或变暗还原时用旧值覆盖；KDE 不可用时才回退到
`brightnessctl` / sysfs 直写。

## 设置

设置对话框只有语言、登录自启动和退出。界面主题跟随桌面，窗口大小和位置由
系统窗口管理器处理。

写操作默认经 PolicyKit 认证。需要免密码时，把用户加入 `clevo-cc-control` 组并
安装 `49-clevo-cc.rules`（安装器 `--allow-user`），仅对本地活动会话和 5 个
硬件动作放行；该组不授予 sysfs 直写权限，配置见
[`docs/install.md`](../docs/install.md#31-免密码硬件写入可选)。

## 托盘与单实例

托盘菜单提供性能模式切换（`▶` 标记当前模式）、打开控制中心和退出。关闭窗口
会隐藏到托盘；`--tray` 启动时窗口不显示。单实例用 `QLocalServer` 实现：
再次启动会唤起已有窗口。

## 自检

```bash
ctest --test-dir build --output-on-failure  # 纯逻辑：曲线/键盘/电源 JSON、音量与 PCI 解析
./run.sh --smoke-test                       # 只测 D-Bus 数据
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  ./run.sh --smoke-ui                       # 加载完整 QML 1.8 秒后退出
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  ./run.sh --smoke-i18n                     # 验证中英切换，标题随笔刷新
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  ./run.sh --screenshot /tmp/clevo-qt.png
```

## 文件

- `CMakeLists.txt`：Qt 6 构建、资源嵌入和 CTest
- `src/main.cpp`：入口、单实例、托盘、自检/截图参数
- `src/backend.*`：D-Bus 线程、语言、autostart、窗口与托盘
- `src/daemonworker.*`：后台 D-Bus 队列、轮询与写入
- `src/hardware.*`：CPU/GPU、内存、磁盘、背光与音量读数
- `src/parsing.*`：曲线/键盘/电源 JSON 解析
- `src/i18n.*`：`i18n.json` 加载与查表
- `pages/`：四个原生控件页面
- `cards/BatteryCard.qml`：电池状态与充电阈值
- `components/FanCurve.qml`：可拖拽的风扇曲线（唯一自绘控件）
- `components/SettingsDialog.qml`：设置对话框
- `utils.js`：曲线插值工具
- `tests/`：不依赖 D-Bus 或显示器的纯逻辑测试
