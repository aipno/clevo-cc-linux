# Clevo Control · P16 24 (PySide6 + QML)

本地轻量 UI，不依赖原项目的 Electron/Tauri 前端。读取和写入都通过已安装的
`org.clevo.CC` D-Bus 守护进程，因此 PolicyKit、持久化和 EC 访问仍由 `clevod`
负责。

## 运行

```bash
cd /home/aipno/code/clevo-cc-linux/ui-pyside
./run.sh
```

依赖：`pyside6`（CachyOS/Arch 系统包）和正在运行的 `clevod`。

## 功能

- CPU / GPU1 风扇转速与温度，1.5 秒刷新
- 风扇模式：Auto / Quiet / MaxQ / Max
- 性能模式：Quiet / Power Saver / Performance / Entertainment
- 电池电量、充电状态、健康度、70–80% 充电窗口（只读展示）
- 本机限制提示：自定义曲线在此 P16 24 上能写入但不生效；RGB 为 `kb_type=38`，未适配

## 自检

```bash
python3 main.py --smoke-test            # 只测 D-Bus 数据
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software \
  python3 main.py --smoke-ui            # 加载 QML 1.5 秒后退出
```
