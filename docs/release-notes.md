> **构建包未经完整验收，不保证所有机型可用。** 仅作方便尝试，请自行评估风险。
> deb/rpm 包含守护进程、CLI 与内核驱动源码（DKMS）；桌面 UI 需从源码运行
> `ui-qt/run.sh`。

### Fix

- 修复 AppSettings 通道不可用时能力信息缺失的问题
- 通过 GCMD 补齐 capabilities 和 profile list 数据。

### Add

- 支持 COLORFUL P16 24 的键盘 RGB（`kb_type=38`，RGB15 单区）
- 添加电源与电池页面
- 添加切换电源模式和查看电池状态
- 添加设置充电阈值
- 添加 UI 登录自启动
- 完善只读 doctor 诊断

### Change

- 桌面 UI 迁移到 C++ / Qt 6 + QML（`ui-qt/`），QML 和翻译表编译进 `clevo-cc-ui`
