# LinuxDoBypass

只注入 `org.linuxdo.community`（LINUX DO App），把它的 TCP 连接用 `IP_BOUND_IF` / `IPV6_BOUND_IF` 绑到 `en0`，绕开 Loon 的 utun；其余 App 与 Loon 规则不变。

## 云端编译
把本目录推到 GitHub 仓库根目录，在 Actions 里运行 `Build LinuxDoBypass`（`macos-15`，无需排队），下载产物 `LinuxDoBypass-deb`。

## 安装（Dopamine rootless，iOS 16.1.1）
```sh
scp com.linuxdo.loonbypass_0.0.1_iphoneos-arm64.deb root@192.168.1.44:/var/jb/tmp/
ssh root@192.168.1.44 'dpkg -i /var/jb/tmp/com.linuxdo.loonbypass_0.0.1_iphoneos-arm64.deb'
```
重开 LINUX DO App 生效，无需 respring。卸载：`dpkg -r com.linuxdo.loonbypass`。

## 验证
打开 LINUX DO 论坛页；如仍失败，看系统日志里 `LinuxDoBypass` 是否打印 `active, en0 index=...`。
注意：若 App 改用 Network.framework 的 out-of-process 连接，本 hook 可能覆盖不到，需实机确认。
