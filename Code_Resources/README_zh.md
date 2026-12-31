# LeKiwi_A1 · Code_Resources（部署与遥操作）

> 在 **犀牛派 A1（AidLux / ARM64）** 上运行 [LeKiwi](https://github.com/huggingface/lerobot) 主机端的完整部署方案：板卡环境、串口/相机识别、校准、零点对齐与排障。
>
> One-command setup for running the LeKiwi robot host on a Rhino Pi A1 (AidLux, ARM64), including calibration and leader-arm zero-alignment helpers.

> 仓库网址：<https://github.com/XIZAINB/lekiwi-Rhinopi-A1>。
> 本目录是主仓库 `lekiwi-rhinopi-a1/` 里的**软件部分**（`Code_Resources/`）；下文命令都默认**已 `cd` 进本目录**再执行。

---

## 1. 这是什么

一块新板卡 + 一台新电脑，`git clone` 之后：

| 关卡 | 做什么 | 命令 | 实测 |
| --- | --- | --- | --- |
| **T1** | 板卡环境 + 启动 host | `a1_bootstrap.sh` → `a1_host.sh start` | ✅ |
| **T2** | 电脑环境 + 键盘遥控底盘 | `win_bootstrap.ps1` → `teleop.ps1 -Keyboard` | ✅ |
| **T3** | 接 leader 臂，校准 + 零点对齐后拖臂遥操作 | `win_calibrate.ps1` → `zero_align.ps1` → `teleop.ps1` | ✅ |
| **T4** | 异常场景的可读报错（拔线 / host 未启动） | — | ⬜ |

> 实测环境：犀牛派 A1（Ubuntu 24.04.3 / aarch64）+ Windows 11 + SO100 leader 臂，2026-10-30。
> 详见第 7 节「实测版本」与 `docs/troubleshooting.md`。

## 2. 这不是什么（重要边界）

- ❌ **不包含校准文件**。`homing_offset` 是**每台机器、每次装配独有**的，无法随仓库分发。
  → 脚本负责「环境 + 配置 + 启动 + 自检」，校准走**带提示的引导流程**，人负责摆臂和按回车。
- ✅ 硬件资料在**同仓库上层目录**：[BOM](../BOM.md)、[3D 打印件](../3D_Printing_Models/)、[装配步骤](../Assembly_Steps_and_Structure_Diagram/Assembly_Steps.md)、[接线图](../Wiring_Diagram/Wiring_diagram.png)、[舵机 ID 设置](../Set_Servo_ID/Set_Servo_ID.md)（源自 [SIGRobotics-UIUC/LeKiwi](https://github.com/SIGRobotics-UIUC/LeKiwi)）。
- ❌ 不包含舵机厂商的调试软件/PDF，请到厂商官网下载。
- ❌ 不修改 lerobot 源码。`lerobot` 按固定 commit 原样 checkout，本仓库只做配置与编排。

> `upstream/lerobot-main/` 是 lerobot 固定 commit 的**源码快照**，仅为阅读/对照方便（例如看
> `examples/lekiwi/` 的原始实现）。**运行时不使用它**：两端都由 bootstrap 脚本各自 clone 到
> `$HOME/lerobot`（板端）/ 本地目录（电脑端），路径由 `config/env` 的 `LEROBOT_DIR` 指定。
> 快照约 87 MB，其中媒体文件走 Git LFS；只想跑脚本、不想下快照可以 `GIT_LFS_SKIP_SMUDGE=1 git clone ...`。

> 本仓库不是 fork。`scripts/teleoperate.py` 与 `scripts/teleoperate_keyboard_only.py`
> 是 lerobot `examples/lekiwi/` 的衍生文件（Apache-2.0，文件头保留原声明并标注改动）。
> 上游 `examples/lekiwi/teleoperate.py` 的 `remote_ip` / `port` 写死在 `main()` 里、没有 CLI 参数，
> 所以只能复制一份改，这是本仓库唯一**改过**上游代码的地方（`upstream/` 里的快照是原样拷贝、一行未改）。

---

## 3. 前置条件

### 硬件

- 犀牛派 A1（实测 Ubuntu 24.04.3 LTS / aarch64；AidLux 系系统也可）
- LeKiwi 底盘 + SO100/101 follower 臂 + 9 个 Feetech STS3215（ID 1~9 已设置）
- **底盘电池已上电** —— 舵机与轮子由底盘电池供电，USB 只给转接板。
  未上电时 `FeetechMotorsBus.scan_port()` 返回空字典，host 会报 `Missing motor IDs: 1~9`
- USB 转接板（舵机总线）、USB 摄像头（腕部）
- leader 遥控臂 + CH343/CH340 USB 线（T3 才需要）

### 软件

- 板卡：`git`、`curl`、能上外网（装 `uv` 与 Python 依赖）
- 电脑：Windows 10/11 + PowerShell 5.1；会用到 `ssh`

### 网络

板卡与电脑在**同一网段**，且路由器未开 AP 隔离。板卡 IP 用 `hostname -I` 查（默认 DHCP，可能变化）。

---

## 4. 快速开始

### 第 1 步 · 板卡端（T1）

**① 查板卡 IP**（记下来，第 2 步要填进电脑端 `config/env` 的 `BOARD_IP`）

```bash
hostname -I        # 形如 192.168.112.249
```

**② 克隆仓库**

```bash
ssh aidlux@<BOARD_IP>
git clone https://github.com/XIZAINB/lekiwi-Rhinopi-A1.git ~/lekiwi-rhinopi-a1
cd ~/lekiwi-rhinopi-a1/Code_Resources     # = /home/aidlux/lekiwi-rhinopi-a1/Code_Resources
```

结果：`ls scripts` 能看到 `a1_bootstrap.sh` / `a1_detect.sh` / `a1_calibrate.sh` / `a1_host.sh`。

**③ 一次性搭环境**（可重复执行，3~5 分钟）

```bash
sh scripts/a1_bootstrap.sh
```

结果：依次打印 `== 1/7 ==` ~ `== 7/7 ==`，中间出现 `[ok] 依赖安装完成`、`[ok] lerobot 可导入`，最后打印 `== 下一步 ==`。
`7/7 自检` 里的 `[!]`（缺 `CAMERA_WRIST` / 缺校准文件 / `host 未运行`）此时**属正常** —— 正是后面几步要做的。
脚本会自动生成 `config/env`（从 `env.example` 复制）并把 lerobot 克隆到 `~/lerobot`。

> 脚本会自动做「瘦身」：把 CUDA 版 torch 换成 CPU 版并清掉 `nvidia`/`cuda`/`triton`。
> A1 没有 NVIDIA GPU，不瘦身的话 `uv sync` 会多下 ~3.4 GB。
> 实测 venv 从 **4.7 GB → 848 MB**，遥操作不受影响。跳过瘦身：`SLIM_VENV=0 sh scripts/a1_bootstrap.sh`。

**④ 探测串口 / 相机，拿到要填的值**

```bash
sh scripts/a1_detect.sh
```

结果：最后一段直接给出建议值（串口名以实测为准）：

```
== 5. 建议写入 config/env 的值 ==
  ROBOT_PORT=/dev/ttyCH343USB0                              # 第 1 段检测到的实际串口
  CAMERA_WRIST=/dev/v4l/by-id/usb-...-video-index0          # 第 4 段标「可采集」的那个
```

- 第 1 段列出舵机总线串口：普通 Linux 是 `/dev/ttyACM0`；**犀牛派 A1（WCH ch343 厂商驱动）是 `/dev/ttyCH343USB0`**（没有 `/dev/ttyACM*`，也没有 `/dev/serial/by-id/`）；有多个就拔插对比确认
- 第 2 段查串口权限：要看到 `[ok] 当前用户 xxx 在 dialout 组`；若 `[!]`，按提示 `sudo usermod -aG dialout aidlux` 后重新 SSH 登录（或 `newgrp dialout`）生效
- 第 3/4 段：列 `/dev/v4l/by-id/` 别名并逐个试开 `/dev/video*`（每个 video 后面标出对应的 by-id 别名，标「可采集」的那个即可用）
- 第 5 段**直接给出 `CAMERA_WRIST=...` 建议值**；没接相机则留空（= 不启用相机）
- 第 6 段会把这两个建议值**自动回填进 `config/env`**（`ROBOT_PORT` / `CAMERA_WRIST`，只改这两行，其它不动）；看到 `[ok] 已回填 config/env: ...` 就配好了，**下面 ⑤ 可跳过**
- 第 7 段给**检查结论**：`[ok] 环境就绪` 才表示识别到设备并回填完成；未就绪（串口没识别 / 不在 dialout 组）会列出要检查的项并以退出码 1 结束，修好后重跑本脚本

**⑤ 改 `config/env` —— 板端只改这 2 项（④ 第 6 段已自动回填，成功可跳过）**

```bash
vi config/env
```

| 要改的键 | 改成什么 | 值从哪来 |
| --- | --- | --- |
| `ROBOT_PORT` | 舵机总线串口；模板默认 `/dev/ttyACM0`，**犀牛派 A1 实测是 `/dev/ttyCH343USB0`** | ④ `a1_detect.sh` 第 1 段列出的实际设备（第 5 段的建议值直接照抄） |
| `CAMERA_WRIST` | 腕部相机 `/dev/v4l/by-id/...` 别名；**留空 = 不启用相机** | ④ `a1_detect.sh` 第 5 段的建议值（第 4 段能看到每个 video 的 by-id 对应关系） |

板端**不用改**的：`BOARD_IP` / `BOARD_USER` / `LEADER_PORT`（这些是电脑端用的，每台机器各有自己的 `config/env`）、
`ROBOT_ID`（默认 `my_kiwi`）、`CONNECTION_TIME_S`（保持 `3600`，别改回上游默认的 30）。

**⑥ 校准 follower 臂**（第一次必做；交互式，需要人在旁边；**底盘电池先上电**）

「校准」就是执行这一条命令，脚本会一步步提示怎么摆臂（已有校准文件会自动跳过，需强制重校加 `--recalibrate`）：

```bash
sh scripts/a1_calibrate.sh
```

过程（**6 个臂关节 + 夹爪**，3 个轮子不用摆；脚本逐关节中文提示）：
  ① 摆「中间位姿」→ 回车（定零点）：6 个臂关节都摆到行程正中间
     （shoulder_pan 朝正前 / shoulder_lift 竖直向上 / elbow_flex 小臂水平 / wrist_flex 水平 / wrist_roll 随意 / gripper 半开）
  ② 扫行程 → 回车：除 wrist_roll 和 3 个轮子外，5 个关节逐个从一端推到另一端再推回
     （shoulder_pan 最左↔最右、shoulder_lift 最低↔最高、elbow_flex 伸直↔折起、wrist_flex 下↔上、gripper 张开↔夹紧）
  ③ 自动验证：逐关节打印量程(°) + 舵机寄存器回读比对，全部正常才打印 `[ok] 校准有效`；有疑点会列出具体关节并以退出码 1 结束
结果：打印 `[ok] 校准有效：9 个关节量程正常，校准文件与舵机寄存器一致`、校准文件路径
      `~/.cache/huggingface/lerobot/calibration/robots/lekiwi/my_kiwi.json`

> `a1_calibrate.sh` 若发现 host 还在跑，会**自动先停掉它**（host 占着串口会连不上舵机）；校准完成后记得回 ⑦ 重新起 host。

**校准完只需接着做 ⑦ 起 host**；若后面接了 leader 臂（第 3 步），任意一侧重新校准后必须重跑 `zero_align.ps1` 做零点对齐。

**⑦ 启动 host**

```bash
sh scripts/a1_host.sh start     # 后台启动
sh scripts/a1_host.sh status    # 看进程 + 日志尾部
sh scripts/a1_host.sh log       # tail -f
sh scripts/a1_host.sh stop      # 停止（扭矩会保持，见下）
```

结果：打印 `[ok] host 就绪（ZMQ 端口 5555 已监听）` 即成功。

> 就绪判据用的是**端口监听**，不是日志文案 —— 上游把 `Waiting for commands...` 打在 INFO 级别，默认不输出。

> `a1_host.sh stop` 是强杀，**不会释放扭矩**，手臂仍是锁死的。
> 要手动摆臂请跑：`sh scripts/a1_host.sh release-torque`

### 第 2 步 · 电脑端（T2）

**① 克隆仓库**

```powershell
git clone https://github.com/XIZAINB/lekiwi-Rhinopi-A1.git C:\lekiwi-rhinopi-a1
cd C:\lekiwi-rhinopi-a1\Code_Resources
```

**② 一次性搭环境**（可重复执行）

```powershell
powershell -ExecutionPolicy Bypass -File scripts\win_bootstrap.ps1
```

结果：依次打印 `== 1/7 ==` ~ `== 7/7 ==`，中间出现 `[ok] checkout: 53feaef ...`、`[ok] 依赖安装完成`、`[ok] lerobot 可导入`；
`5/7 串口设备` 会把候选 leader 串口自动写进 `config\env` 的 `LEADER_PORT`；
末尾 `[!]`（`BOARD_IP 还是示例值`、`缺少 leader 校准文件`）**属正常**，往下走即可。

**③ 改 `config\env` —— 电脑端只改这 2 项（`LEADER_PORT` 一般已自动填好）**

```powershell
notepad config\env
```

| 要改的键 | 改成什么 | 值从哪来 |
| --- | --- | --- |
| `BOARD_IP` | 板卡实际 IP，如 `192.168.112.249` | 板卡上 `hostname -I` 的输出（第 1 步 ①） |
| `BOARD_USER` | 板卡 SSH 用户名，默认 `aidlux` | AidLux 系统是 `aidlux`；Ubuntu 系统填板上用户名 |
| `LEADER_PORT` | leader 臂串口，如 `COM37` | ② 的 `5/7 串口设备` 自动探测写入；也可 `win_bootstrap.ps1 -DetectOnly` 查看 |

电脑端**不用改**的：`LEROBOT_DIR` / `LEROBOT_COMMIT`（默认即锁定版本）、`CAMERA_WRIST` / `ROBOT_PORT`（板端用的）。
板卡与电脑需在**同一网段**（路由器不要开 AP 隔离）。

**④ 纯键盘验证底盘 / 相机**（不需要 leader 臂）

```powershell
powershell -ExecutionPolicy Bypass -File scripts\teleop.ps1 -Keyboard
```

结果：连上 host 后出现按键提示，按 `w/a/s/d` 底盘能动，`Ctrl+C` 退出。

| 按键 | 作用 |
| --- | --- |
| `w` / `s` | 前进 / 后退 |
| `a` / `d` | 左移 / 右移 |
| `z` / `x` | 原地左转 / 右转 |
| `r` / `f` | 加速 / 减速（0.1 / 0.2 / 0.3 m/s） |
| `Ctrl+C` | 退出（底盘由 host 看门狗 0.5 s 内自动停） |

> 想同时看腕部相机画面，加 `-Rerun`：`teleop.ps1 -Keyboard -Rerun`（或 `config/env` 里设 `SHOW_RERUN=1`）。
> 纯键盘模式默认**不弹**可视化窗口。

### 第 3 步 · 接 leader 臂（T3）

**① 确认 leader 串口**

```powershell
powershell -ExecutionPolicy Bypass -File scripts\win_bootstrap.ps1 -DetectOnly
```

结果：打印 `[ok] 候选 leader 串口：COMxx`；与 `config\env` 的 `LEADER_PORT` 不一致就改它（换 USB 口后会变）。

**② 校准 leader 臂**（交互式，按提示摆臂并按回车）

```powershell
powershell -ExecutionPolicy Bypass -File scripts\win_calibrate.ps1
```

结果：打印 `[ok] 校准文件：C:\Users\<你>\.cache\huggingface\lerobot\calibration\teleoperators\so_leader\my_awesome_leader_arm.json`。

「中间位姿」参考（和 follower 校准时摆法一致，`zero_align.ps1` 才容易对上）：shoulder_pan 朝正前 / shoulder_lift 竖直向上 / elbow_flex 小臂水平 / wrist_flex 水平 / wrist_roll 随意 / gripper 半开。

**③ 零点对齐**（自动：SSH 停 host、松扭矩 → 提示把两臂摆成同一姿势 → 重启 host → 测差/对齐/复测）

```powershell
powershell -ExecutionPolicy Bypass -File scripts\zero_align.ps1
```

结果：最后打印 `[ok] 对齐完成且残差在 1° 内`。

**④ 遥操作**

```powershell
powershell -ExecutionPolicy Bypass -File scripts\teleop.ps1
```

结果：拖 leader 臂，follower 跟着动；`Ctrl+C` 退出。

> **任意一侧重新校准过，都必须重跑 `zero_align.ps1`**，否则遥操作会出现固定角度偏差。

---

## 4.1 日常命令速查（配好之后）

| 目的 | 命令 |
| --- | --- |
| 启动 host | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1/Code_Resources && sh scripts/a1_host.sh start"` |
| 停止 host | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1/Code_Resources && sh scripts/a1_host.sh stop"` |
| 看日志 | `ssh aidlux@<IP> "tail -f ~/host.log"` |
| 释放扭矩 | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1/Code_Resources && sh scripts/a1_host.sh release-torque"` |
| 键盘遥控 | `powershell -ExecutionPolicy Bypass -File scripts\teleop.ps1 -Keyboard -Rerun` |
| leader 遥控 | `powershell -ExecutionPolicy Bypass -File scripts\teleop.ps1` |
| 重新对齐 | `powershell -ExecutionPolicy Bypass -File scripts\zero_align.ps1` |
| 重启 host（先停再起） | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1/Code_Resources && sh scripts/a1_host.sh stop && sh scripts/a1_host.sh start"` |

---

## 4.2 关掉之后怎么再启动

`a1_bootstrap.sh` / `win_bootstrap.ps1`（环境）与 `a1_calibrate.sh` / `win_calibrate.ps1` + `zero_align.ps1`（校准）
**都只做一次**。之后每次关掉再想用，只做下面的事，顺序不能反：**先板卡 host，后电脑遥操作**。

### 情形 A · 只关了电脑端（`Ctrl+C` 或关掉 PowerShell 窗口）

host 还在板卡上跑，重新连一次就行：

```powershell
cd C:\lekiwi-rhinopi-a1\Code_Resources
powershell -ExecutionPolicy Bypass -File scripts\teleop.ps1               # leader 臂 + 键盘底盘
powershell -ExecutionPolicy Bypass -File scripts\teleop.ps1 -Keyboard     # 只有键盘
```

### 情形 B · host 也停了（跑过 stop / 板卡重启过 / host 存活时间到了）

先启动板端 host，`start` 会等到 5555 端口监听才返回 `[ok] host 就绪`：

```powershell
ssh aidlux@192.168.112.249 "cd ~/lekiwi-rhinopi-a1/Code_Resources && sh scripts/a1_host.sh start"
```

再跑情形 A 的命令。也可以登进板卡里操作：

```bash
ssh aidlux@192.168.112.249
cd ~/lekiwi-rhinopi-a1/Code_Resources
sh scripts/a1_host.sh status    # 先确认是不是已经在跑
sh scripts/a1_host.sh start
```

> - 已有 host 在跑时 `start` 会报「host 已在运行」并以非 0 退出 —— 不是故障，`status` 能看到进程就别重复起。
> - 想真正重启就 `stop` 再 `start`（脚本没有单独的 `restart` 子命令）。
> - `CONNECTION_TIME_S=3600` 是 host 的**总存活时间**，从 `start` 起算满 1 小时会自己退出（上游默认只有 30 s），
>   属于正常现象，按情形 B 重启即可。

### 情形 C · 板卡断电 / 换网后连不上（DHCP 换了 IP）

板卡 IP 由 DHCP 分配、可能变化（当前实测为 `192.168.112.249`）。连接失败时先查 IP，再改电脑端配置：

```bash
ssh aidlux@192.168.112.249 "hostname -I"     # 1) 查板卡当前 IP
```

```powershell
# 2) 把新 IP 写进电脑端 config\env 的 BOARD_IP，然后验证端口
Test-NetConnection 192.168.112.249 -Port 5555
```

通了再按情形 A / B 启动。`teleop.ps1` 连不上时会直接提示「IP 是否变了」，并打印板端启动命令。

### 关掉再开，哪些要重做？

| 操作 | 关掉再开要不要重做 |
| --- | --- |
| 底盘电池上电 | **要** —— USB 不给舵机供电，没上电 host 会报 `Missing motor IDs: 1~9` |
| `a1_host.sh start` | **要** —— host 不是 systemd 服务，不随开机自启 |
| `a1_bootstrap.sh` / `win_bootstrap.ps1` | 不用 —— 只在换板卡 / 换电脑 / 升级 lerobot 时跑 |
| follower / leader 校准 | 不用 —— 校准文件存在磁盘上；拆装舵机、改舵机 ID 才需重校 |
| `zero_align.ps1` | 不用 —— 只有重新校准过、拆过舵机、或出现固定偏差时才跑 |
| 确认 `LEADER_PORT` | 换了 USB 口才要：`win_bootstrap.ps1 -DetectOnly` |

校准文件位置（重启、断电都不会丢）：

- 板端 follower：`~/.cache/huggingface/lerobot/calibration/robots/lekiwi/<ROBOT_ID>.json`
- 电脑端 leader：`%USERPROFILE%\.cache\huggingface\lerobot\calibration\teleoperators\so_leader\<LEADER_ID>.json`

### 建议的关闭顺序

1. 电脑端 `Ctrl+C` 退出遥操作（底盘由 host 看门狗 0.5 s 内自动停）
2. （可选）板端 `sh scripts/a1_host.sh stop`
3. 断底盘电池

> `stop` 是强杀、**不释放扭矩**。收工前想把手臂掰回原位，先 `stop` 再 `sh scripts/a1_host.sh release-torque`。

---

## 5. 配置项（`config/env`）

一份文件，shell / Python / PowerShell 共用（PowerShell 通过脚本解析，不再单独维护 `env.ps1`）。

| 键 | 默认 | 说明 |
| --- | --- | --- |
| `BOARD_IP` | — | 板卡 IP |
| `BOARD_USER` | `aidlux` | SSH 用户 |
| `BOARD_REPO` | `$HOME/lekiwi-rhinopi-a1/Code_Resources` | 板上的本仓库路径 |
| `LEROBOT_DIR` | `$HOME/lerobot` | lerobot 代码路径 |
| `LEROBOT_COMMIT` | `53feaef37b67e8f4c23b6953e880ff535e39d6fe` | 固定的 lerobot commit，必须写完整 40 位 SHA（两端必须一致） |
| `ROBOT_ID` | `my_kiwi` | follower 的校准 ID（板端） |
| `ROBOT_PORT` | `/dev/ttyACM0`（犀牛派 A1 为 `/dev/ttyCH343USB0`） | 舵机总线串口（板端）；以 `a1_detect.sh` 第 5 段建议值为准 |
| `CAMERA_WRIST` | 空 | 腕部相机；**留空 = 不启用相机** |
| `CAMERA_FPS` / `CAMERA_WIDTH` / `CAMERA_HEIGHT` / `CAMERA_ROTATE` | `30 / 480 / 640 / 90` | 相机参数 |
| `ZMQ_CMD_PORT` / `ZMQ_OBS_PORT` | `5555 / 5556` | ZMQ 端口 |
| `CONNECTION_TIME_S` | `3600` | host 存活时间（默认 30 s 会自动退出） |
| `CLIENT_ID` | `my_lekiwi` | 控制端本地标识 |
| `LEADER_PORT` | `COM11` | leader 串口（电脑端） |
| `LEADER_ID` | `my_awesome_leader_arm` | leader 校准 ID |
| `SLIM_VENV` | `1` | 板端瘦身（换 CPU torch + 清 CUDA），`0` 关闭 |
| `ARM_HOLD_DEADBAND` | `0.5` | 纯键盘模式：回写死区（度），小于此变化不更新目标 |
| `ARM_HOLD_ALPHA` | `0.6` | 纯键盘模式：EMA 平滑系数（越小越稳、越迟钝） |
| `ARM_HOLD_MAX_JUMP` | `10.0` | 纯键盘模式：单帧跳变超过此值视为总线坏包并丢弃 |
| `SHOW_RERUN` | `0` | `1` = 默认弹 rerun 可视化窗口 |
| `MAX_RELATIVE_TARGET` | 空 | 单步最大变化量；留空不限 |

> 想临时覆盖某个值：直接设同名环境变量即可（如 `ROBOT_PORT=/dev/ttyACM1 sh scripts/a1_host.sh start`）。

---

## 6. 验收（发布/交付前跑一遍）

- [x] **T1**：新 A1 跑通 `a1_bootstrap.sh`，`a1_host.sh start` 报「host 就绪」，电脑端 `Test-NetConnection <BOARD_IP> -Port 5555/5556` 均为 True
- [x] **T2**：`teleop.ps1 -Keyboard` 能控底盘、`-Rerun` 有画面
- [x] **T3**：leader 校准 + 零点对齐后，拖臂无固定偏差（实测残差 0.13°）
- [ ] **T4**：抽掉相机 / 拔网线 / host 未启动，脚本给出**人能看懂的错误**而不是 traceback

> 遇到问题先看 [`docs/troubleshooting.md`](docs/troubleshooting.md)（板端 / 连接 / 校准 / 维护 四类共 40 条实测坑）。

---

## 7. 实测版本

| 组件 | 版本 |
| --- | --- |
| lerobot | commit `53feaef` |
| 板卡 | 犀牛派 A1（Ubuntu 24.04.3 / 内核 6.6.65-qli，aarch64） |
| Python（板端） | 3.12.3（由 `uv` 管理） |
| torch（板端） | `2.8.0+cpu`（瘦身后，`cuda_available: False`） |
| uv | 0.13.6 |
| 板端 venv 体积 | 848 MB（瘦身前 4.7 GB） |
| leader 臂 | SO100 leader + CH343（`COM11`） |
| 零点对齐实测 | 对齐前最大偏差 12.48°（`wrist_roll`）→ 对齐后**残差 0.13°** |
| 电脑端 | Windows 11 + PowerShell 5.1 |

> 版本矩阵以 `sh scripts/a1_bootstrap.sh` 末尾自检输出为准；升级 lerobot 前请先跑 T1~T4。

---

## 8. 已知限制与未验证项

- **T4 异常关未验证**：拔 USB / 拔网线 / host 未启动时脚本的报错友好度还没系统测过
- **全新 clone 的完整安装未跑**：T2 验收时复用了已有 venv（快速路径）；`win_bootstrap.ps1` 从零装 lerobot 的完整路径待验证
- **不含数据集录制/训练/评估**：上游 `record.py` / `replay.py` / `evaluate.py` 已覆盖，本仓只做到遥操作
- **只验证过单相机**：`CAMERA_WRIST` 一个；多相机需自行扩展 `a1_host.py::build_cameras()`
- **不覆盖 Windows 底盘以外的控制端**：macOS / Linux 控制端未实测
- **`uv sync` 后再跑 `a1_slim_venv.sh` 是幂等的**，但每次 `a1_bootstrap.sh` 都会重装再瘦身一次（走本地缓存，不算慢）

---

## 9. 目录结构

```
.
├── README.md
├── LICENSE                    # Apache-2.0
├── .gitattributes             # 锁 *.sh/*.py = LF，*.ps1 = CRLF
├── config/
│   ├── env.example            # 模板；bootstrap 会复制成 config/env（已 gitignore）
│   └── env                    # 本机配置（不入库）
├── scripts/
│   ├── _env.py / _env.ps1     # config/env 读取器（sh/py/ps 共用同一份）
│   ├── a1_bootstrap.sh        # 板端：apt → uv → clone lerobot@commit → sync → 瘦身 → 自检
│   ├── a1_slim_venv.sh        # 板端：CUDA torch → CPU torch，清 nvidia/cuda/triton
│   ├── a1_detect.sh           # 板端：串口 / 相机探测，输出建议配置
│   ├── a1_calibrate.sh/.py    # 板端：follower 校准引导（cameras={} 不依赖相机）
│   ├── a1_host.sh             # 板端：start / stop / status / log / release-torque
│   ├── a1_host.py             # 板端：读 config/env 启动 host（不改上游源码）
│   ├── win_bootstrap.ps1      # 电脑端：环境准备 + COM 口探测 + 自检
│   ├── win_calibrate.ps1      # 电脑端：leader 校准引导
│   ├── teleop.ps1             # 电脑端：遥操作入口（-Keyboard / -Rerun）
│   ├── zero_align.ps1         # 电脑端：零点对齐一条命令
│   ├── teleoperate.py         # 上游衍生：读 config/env + 图像降频（LOG_FPS=5）
│   ├── teleoperate_keyboard_only.py  # 上游衍生：纯键盘 + 三层滤波
│   ├── align_leader_to_follower.py   # 零点对齐算法（支持 --dry-run）
│   ├── measure_offset_once.py        # 只读测差（= align --dry-run）
│   └── release_torque.py             # 板端：释放扭矩
├── docs/
│   └── troubleshooting.md     # 实测踩坑表（板端 / 连接 / 校准 / 维护）
└── upstream/
    └── lerobot-main/          # lerobot 固定 commit 源码快照（只读参考，不参与运行）
```

---

## 10. 许可证

Apache-2.0，见 [LICENSE](LICENSE)。lerobot 为 Apache-2.0；硬件设计属于 SIGRobotics-UIUC/LeKiwi。
