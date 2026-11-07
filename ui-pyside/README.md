# Clevo Control Center · Qt (PySide6 + QML)

本目录是项目的桌面 UI（PySide6 + QML）。读取与写入只经过 `org.clevo.CC`
D-Bus 守护进程，PolicyKit、持久化和 EC 访问都不在 UI 进程里。

D-Bus 调用在独立的 `QThread` 中执行，PolicyKit 授权或慢速硬件读写不会冻结窗口。

界面使用 Qt Quick Controls 的 Fusion 风格和系统调色板，窗口、标签页、下拉框、
滑块、开关和对话框都是 Qt 原生控件；只有风扇曲线需要自绘。

## 运行

```bash
cd ui-pyside
./run.sh                 # 打开控制中心
./run.sh --tray          # 登录自启动时使用：只驻留托盘
```

依赖：`pyside6`（CachyOS/Arch 系统包）和正在运行的 `clevod`。

## 页面

| 页面 | 内容 |
|---|---|
| 系统 | CPU/GPU 型号与占用、性能/风扇模式、内存与硬盘、风扇转速、屏幕亮度/音量 |
| 风扇 | 风扇模式（Auto / Quiet / MaxQ / Max / Customize）、自定义四段曲线（可拖拽两个端点、保存 / 还原配置 / 还原默认）、转速 |
| LED 键盘 | 模式、亮度、系统取色对话框、单区或多区颜色；显示固件与后端信息 |
| 电源与电池 | 外接电源、桌面电源模式、电池电量/健康度/循环次数、标准阈值和 FlexiCharger 原生档位 |

顶栏是原生标签页，右侧提供刷新、中英文切换和设置。底部状态栏显示守护进程状态、
数据新鲜度和错误信息。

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
python3 -m unittest discover -s tests -v  # 纯逻辑：曲线/键盘 JSON
python3 main.py --smoke-test            # 只测 D-Bus 数据
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  python3 main.py --smoke-ui            # 加载完整 QML 1.8 秒后退出
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  python3 main.py --smoke-i18n          # 验证中英切换，标题随笔刷新
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  python3 main.py --screenshot /tmp/clevo-qt.png
```

## 文件

- `main.py`：入口、单实例、托盘、自检/截图参数
- `backend.py`：D-Bus 线程、语言、autostart、窗口与托盘
- `hardware.py`：CPU/GPU、内存和磁盘读数
- `pages/`：四个原生控件页面
- `cards/BatteryCard.qml`：电池状态与充电阈值
- `components/FanCurve.qml`：可拖拽的风扇曲线（唯一自绘控件）
- `components/SettingsDialog.qml`：设置对话框
- `utils.js`：曲线插值工具
- `tests/`：不依赖 D-Bus 或显示器的纯逻辑测试
