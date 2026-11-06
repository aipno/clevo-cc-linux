# Clevo Control Center · Qt (PySide6 + QML)

本目录是项目的桌面 UI（PySide6 + QML）。读取与写入只经过 `org.clevo.CC`
D-Bus 守护进程，PolicyKit、持久化和 EC 访问都不在 UI 进程里。

D-Bus 调用在独立的 `QThread` 中执行，PolicyKit 授权或慢速硬件读写不会冻结窗口。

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
| 概览 | CPU/GPU 占用环、温度/频率/风扇、内存与 zram/swap、硬盘占用、性能模式 |
| 风扇 | 风扇模式（Auto / Quiet / MaxQ / Max / Customize）、自定义四段曲线（可拖拽两个端点、保存 / 还原配置 / 还原默认）、转速历史 |
| RGB 灯效 | 灯效模式、亮度、颜色选择器、单区/多区预览；USB HID 后端还会显示 6×20 按键网格 |
| 电源与电池 | 外接电源、桌面电源模式、电池电量/健康度/循环次数、标准阈值和 FlexiCharger 原生档位 |

顶栏包含守护进程状态、数据新鲜度、中英文切换、刷新、最小化、全屏和关闭到托盘。
窗口无原生边框，可拖动标题栏、拖拽边缘缩放。

## 设置

- **个性化**：深/浅色、壁纸（从壁纸提取强调色）、强调色、卡片颜色、透明度、
  动画开关/速度、文字颜色、品牌文字、自定义 logo。
- **显示**：16:9 / 16:10 比例、分辨率预设、恢复默认；窗口尺寸会记住。
- **键盘灯**：模式、亮度、颜色/分区应用、按键网格预览。
- **应用程序**：登录自启动（写入当前用户的 XDG autostart 条目，登录时仅驻留托盘）、
  界面语言、退出。

## 托盘与单实例

托盘菜单提供性能模式切换（`▶` 标记当前模式）、打开控制中心和退出。关闭窗口
会隐藏到托盘；`--tray` 启动时窗口不显示。单实例用 `QLocalServer` 实现：
再次启动会唤起已有窗口。

## 自检

```bash
python3 -m unittest discover -s tests -v  # 纯逻辑：曲线/键盘 JSON、调色板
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
- `backend.py`：D-Bus 线程、外观/主题/壁纸/logo、autostart、窗口与托盘
- `hardware.py`：CPU/GPU、内存和磁盘读数
- `cards/`、`pages/`、`components/`：QML 页面与组件
- `assets/`：默认壁纸与 logo
- `utils.js`：颜色、曲线插值和拖拽换算
- `tests/`：不依赖 D-Bus 或显示器的纯逻辑测试
