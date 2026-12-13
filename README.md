# 键盘布局清理工具（KeyboardLayoutCleaner）

解决 Windows 11 那个经典问题：**「设置里根本没有这个语言，但 Win+Space / 任务栏键盘布局里一直有一个删不掉的输入法」**（最常见的是 `SQI 阿尔巴尼亚语`，也有多出来的 `ENG 英语(美国)`）。

> ## ⏱️ 时效性说明（请先读）
>
> **本工具是 2025–2026 年 Windows 11（24H2 / 25H2，`26100` / `26200` 分支）的阶段性产物，不是永久方案。**
>
> 它绕的是当前实现里「用户配置 / 登录界面配置 / 受保护语言配置 / 会话已加载布局」这**四份数据不同步**的问题。这类实现细节随时可能被 Windows 的下一次改动推翻：
>
> - 微软**没有**把它列为已知 bug，也**没有任何更新**修复它（截至 2026-12 的 25H2 仍在复现）；
> - 如果将来某个版本重写了输入/语言服务、或者干脆修好了这个同步问题，**本工具就完全没用了**；
> - 反之，如果注册表结构变了，脚本也可能失效——遇到 `reg query` 找不到键、或清理后症状不变，先看这里；
> - 所以：**先试「设置 → 语言和区域」能不能删；删不掉再上本工具**。工具装了守卫任务也只是兜底，Windows 一修好就可以按 `Uninstall.ps1` 全部卸掉。
>
> 一句话：**它是「等微软修」期间的临时补丁，别当长期方案。**

> 原理、排查过程和验证结果见文末。

---

## 为什么删不掉

Windows 里「输入法/键盘布局」其实有三份数据，不同界面看的是不同那一份：

| 数据 | 位置 | 谁在用 |
|---|---|---|
| ① 用户配置 | `HKCU\Control Panel\International\User Profile`、`HKCU\Keyboard Layout\Preload` | 「设置 → 时间和语言 → 语言和区域」 |
| ② 登录界面/默认用户 | `HKU\.DEFAULT\...`（磁盘上 `C:\Windows\System32\config\DEFAULT`） | 锁屏、登录界面，以及**每次登录/解锁**由 `LogonUI.exe` 写回 |
| ③ 受保护语言配置 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\SystemProtectedUserData\<SID>\AnyoneRead\LanguageProfile` | `LogonUI.exe` 在登录时据此重建 ② |
| ④ 当前会话 | 由 ② 加载进会话的 HKL 列表 | **Win+Space / 任务栏弹窗实际显示的就是它** |

所以会出现：设置里删了没效果（改的是 ①）、注册表删了重启又回来（② 被 ③ 重建）、弹窗一直显示（④ 还挂着）。

## 用法（小白版：三步）

1. **解压**下载的 zip（别在压缩包里直接双击）。
2. 双击 **`1-一键修复.cmd`** → 弹出 UAC 点「是」→ 等它跑到「完成」。
3. **重启电脑**，再按 `Win + 空格` 看那个「键盘布局」弹窗——多出来的输入法就没了。

> 想还原？双击 `2-一键卸载.cmd` 即可（清理前会自动备份注册表，备份在 `backup\<时间戳>\`）。

**国内下载（夸克网盘，推荐）**：https://pan.quark.cn/s/0db6149666a0?pwd=VmUW 提取码 `VmUW`
**GitHub 下载（备用）**：[Releases · v1.0.0](https://github.com/jikk2009/windows-keyboard-layout-cleaner/releases/latest)

## 用法（详细版）

> ⚠️ 先创建还原点或至少备份。脚本会自动把相关注册表项导出到 `backup\<时间戳>\`。

**下载最新版**：[Releases · v1.0.0](https://github.com/jikk2009/windows-keyboard-layout-cleaner/releases/latest)（`KeyboardLayoutCleaner.zip`），或直接克隆本仓库。

### 第一步：清注册表（管理员）

```powershell
# 右键「使用 PowerShell 运行」，或在管理员 PowerShell 里：
powershell -ExecutionPolicy Bypass -File .\Clean-KeyboardLayout.ps1 -InstallGuard
```

- 默认清理布局 ID `0000041c`（阿尔巴尼亚语）；其他布局用 `-LayoutId 00000409` 这样传，可传多个。
- `-InstallGuard` 会装两个 SYSTEM 计划任务（开机 / 登录时自动清理），防止复发。
- 会顺带清理 `C:\Users\Default\NTUSER.DAT`（新建用户模板）。

### 第二步：卸掉会话里已经挂着的（普通权限）

```powershell
powershell -ExecutionPolicy Bypass -File .\Watch-KeyboardLayout.ps1
```

它每 1.5 秒检查一次会话布局，发现目标就 `UnloadKeyboardLayout`，日志在 `%LOCALAPPDATA%\KeyboardLayoutCleaner\watch.log`。
想开机自启：把这条命令加进 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`。

### 第三步：重启验证

重启后打开「键盘布局」弹窗，应该只剩你自己装的输入法。

### 卸载

```powershell
# 管理员
powershell -ExecutionPolicy Bypass -File .\Uninstall.ps1
```

再导入 `backup\<时间戳>\*.reg` 即可恢复原状。

---

## 常见问题

**Q：清理后系统还能正常用吗？**
A：只删目标布局的注册表项，中文/英文等你自己的输入法不动。脚本会先备份。

**Q：为什么 `HKU\.DEFAULT` 改了不生效？**
A：这份配置在部分机器上是**只读回写**的——内存改动不会落到 `config\DEFAULT`，重启就从磁盘旧副本恢复。这也是「清了又回来」的常见原因；必要时用 `reg save` + `reg restore` 把它写回磁盘（本工具主要依赖守卫任务兜底）。

**Q：会不会影响游戏/性能？**
A：不会。监视器只调用 `GetKeyboardLayoutList`（只读、微秒级），不装驱动、不注入 DLL、不挂钩键鼠；PowerShell 版常驻约 80 MB，可自行编译成 C#/C++ 小工具降到几 MB。

**Q：这算微软的 bug 吗？**
A：微软官方只在 Q&A 里承认「不同系统上下文之间输入设置会周期性同步，可能临时多出布局」，没有正式列为 bug，也没有更新修复它。所以只能本地清理 + 守卫。

## 文件清单

| 文件 | 作用 | 权限 |
|---|---|---|
| `Clean-KeyboardLayout.ps1` | 主清理脚本（`.DEFAULT` / 受保护配置 / 新建用户模板） | 管理员 |
| `Install-Guard.ps1` | 部署开机 + 登录守卫任务 | 管理员 |
| `Guard.ps1` | 守卫本体（被部署到 `C:\Windows\Temp\klc-guard.ps1`） | SYSTEM |
| `Watch-KeyboardLayout.ps1` | 会话级监视，卸载已挂载的目标布局 | 普通用户 |
| `Uninstall.ps1` | 删除任务 / 自启 / 进程 | 管理员 |

> 注意：`.ps1` 文件必须保存为 **UTF-8 带 BOM**，否则 Windows PowerShell 5.1 会把中文路径读成乱码。

### 受保护项删不掉怎么办

`SystemProtectedUserData` 下的键 ACL 只给 `SYSTEM` 和本机 `Administrator`，普通管理员会「拒绝访问」。脚本会先尝试直接删，失败时有两种办法：

1. 以 `SYSTEM` 身份运行（建一个一次性计划任务，实测有效）：

```cmd
:: 1) 写一个批处理（把 <SID> 换成实际值）
echo reg delete "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\SystemProtectedUserData\<SID>\AnyoneRead\LanguageProfile" /f > C:\Windows\Temp\del.cmd

:: 2) 建 SYSTEM 任务并立即运行
schtasks /create /tn TmpDel /tr C:\Windows\Temp\del.cmd /sc once /st 00:00 /ru SYSTEM /rl HIGHEST /f
schtasks /run /tn TmpDel
timeout /t 5
schtasks /delete /tn TmpDel /f
```

2. 或者用 `reg export` 备份后，在 PE / 另一台机器上挂载修改。

## 已验证环境

Windows 11 25H2（26200.9974），症状：会话里始终挂着 `0x041C041C`，`LogonUI.exe` 每次解锁写回 `HKU\.DEFAULT`，源头是装机镜像留下的 SID `-1000` 的 `LanguageProfile`。

## 参考

- Microsoft Q&A：Windows 11 输入法始终存在 SQI 阿尔巴尼亚语
- Microsoft Q&A：Windows 11 keeps automatically adding a "ghost" keyboard layout
- Microsoft Q&A：删除不掉的键盘布局（复制设置 / 区域设置）

## 许可

MIT License，见 [LICENSE](LICENSE)。随便用、改、转；出问题自负（建议先备份/建还原点）。
