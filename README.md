# Ljy.App.Tool（满灵）

一个 iOS 上的「超级 App」宿主：集成工具、阅读、记账、互动、游戏、论坛等多种独立业务，按需加载、即插即用。

## 文档

- [项目架构 - 框架说明](docs/项目架构-框架说明.md)：分层结构、模块协议、路由与懒加载、跨模块通信、UI 规范、新增模块步骤、坑点
- [项目调试 - 启动](docs/项目调试-启动.md)：Web 预览、热重载、iOS 调试、静态检查与常见问题

## 快速开始

```powershell
D:\Tools\Flutter\bin\flutter.bat pub get
D:\Tools\Flutter\bin\flutter.bat run -d web-server --web-port 5178
```

浏览器打开 `http://localhost:5178` 预览。iOS 构建需在 macOS + Xcode 上进行。
