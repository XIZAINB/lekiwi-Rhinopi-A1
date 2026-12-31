# LeKiwi_A1 —— 移动机械臂机器人（基于 LeRobot）

> LeKiwi 是一个开源的**移动机械臂机器人**：三全向轮差速底盘 + 六自由度机械臂 + 软夹爪，由 9 个 FEETECH STS3215 总线舵机驱动。软件栈基于 [LeRobot](https://github.com/huggingface/lerobot)，主控为**犀牛派 RhinoPi A1**（ARM64 板卡），在 Windows 电脑上遥控操作——可用 SO100 leader 臂拖拽遥控，也可纯键盘遥控。

![cover](cover1.jpg)

![演示动图：键盘遥控与拖臂遥操作](lekiwi-demo.gif)

---

## 目录

- [LeKiwi\_A1 —— 移动机械臂机器人（基于 LeRobot）](#lekiwi_a1--移动机械臂机器人基于-lerobot)
  - [目录](#目录)
  - [本仓库包含什么](#本仓库包含什么)
  - [硬件概览](#硬件概览)
  - [仓库目录结构](#仓库目录结构)
  - [快速开始 —— 三个阶段](#快速开始--三个阶段)
    - [T1 · 板卡端：搭建 host 环境](#t1--板卡端搭建-host-环境)
    - [T2 · 电脑端：环境准备 + 键盘遥控](#t2--电脑端环境准备--键盘遥控)
    - [T3 · 接 leader 臂：校准、零点对齐、拖臂遥操作](#t3--接-leader-臂校准零点对齐拖臂遥操作)
  - [日常命令速查](#日常命令速查)
  - [关掉之后怎么再启动](#关掉之后怎么再启动)
  - [配置项（config/env）](#配置项configenv)
  - [排障](#排障)
  - [实测版本与已知限制](#实测版本与已知限制)
  - [许可证](#许可证)

---

## 本仓库包含什么

本仓库把搭建并运行一台 LeKiwi 机器人所需的全部资料放在一起：

| 类别 | 内容 |
| --- | --- |
| **硬件** | [物料清单 BOM](BOM.md)、[3D 打印件](3D_Printing_Models/)、[装配步骤](Assembly_Steps_and_Structure_Diagram/Assembly_Steps.md)、[接线图](Wiring_Diagram/Wiring_diagram.png)、[舵机 ID 设置](Set_Servo_ID/Set_Servo_ID.md)、关节命名对照（[URDF_JOINT_NAMES.md](URDF_JOINT_NAMES.md)） |
| **软件** | 板卡 host 与电脑端遥控的部署/遥操作脚本（详见 [Code_Resources/](Code_Resources/README_zh.md)） |

> 软件部分（[`Code_Resources/`](Code_Resources/README_zh.md)）衍生自上游
> [`lekiwi-Rhinopi-A1`](https://github.com/XIZAINB/lekiwi-Rhinopi-A1) 部署仓库：一条命令完成环境搭建、
> host 启停、校准与零点对齐辅助、纯键盘遥操作。
> 它**不是 fork**，也没有改动 lerobot 源码——`upstream/lerobot-main/` 只是固定 commit 的只读参考快照。

---

## 硬件概览

- **主控**：犀牛派 RhinoPi A1（阿加犀 APLUX，ARM64 / AidLux 或 Ubuntu 24.04.3）—— 运行 lerobot host。
- **底盘**：3 个 4 英寸（100 mm）全向轮，每个轮由一台 STS3215 舵机驱动（ID **7~9**）。
- **机械臂**：六自由度 + 软夹爪，6 个 STS3215 舵机（ID **1~6**）+ 2 块串口舵机驱动板（12 V 外供电）。
- **供电**：2 块 12 V 5 A 锂电池（一块给底盘和机械臂，一块给犀牛派 A1；无需降压稳压器）。
- **感知**：USB 腕部摄像头（可选，默认关闭）、SO100 leader 臂用于拖拽遥操作。
- **控制端**：Windows 10/11 电脑（PowerShell 5.1）—— 遥控客户端。

完整物料与购买链接见 [BOM.md](BOM.md)；3D 打印件见 [3D_Printing_Models/](3D_Printing_Models/)；
详细装配见 [Assembly_Steps_and_Structure_Diagram/Assembly_Steps.md](Assembly_Steps_and_Structure_Diagram/Assembly_Steps.md)。

> **使用前必须先设置舵机 ID**（机械臂 1~6 号由底座到夹爪；底盘 7~9 号逆时针）。
> 操作步骤见 [Set_Servo_ID/Set_Servo_ID.md](Set_Servo_ID/Set_Servo_ID.md)（使用飞特 FTServo Debug 工具）。

---

## 仓库目录结构

```
lekiwi-rhinopi-a1/
├── README.md                          # 快速开始指南（英文）
├── README_zh.md                       # 本中文版
├── BOM.md                             # 物料清单（含购买链接）
├── URDF_JOINT_NAMES.md                # LeRobot 与 URDF 关节命名对照
├── cover1.jpg / cover2.jpg            # 项目封面图
├── lekiwi-demo.gif                    # 演示动图（README 顶部）
├── Demonstration.mp4                  # 成品演示视频
│
├── 3D_Printing_Models/                # 3D 打印 STL 文件
│   ├── Arm.stl / Claw.stl             # 机械臂与软夹爪零件
│   ├── base_plate_layer1/2.stl        # 底盘（上下底板）
│   ├── drive_motor_mount(_v2).stl     # 轮驱动电机座
│   ├── Wheel_Connector.stl / servo_wheel_hub.stl
│   ├── base_camera_mount.stl / wrist_camera_mount.stl
│   ├── jetson_holder.stl / pi_case_top|bottom.stl
│   ├── battery_mount(_eu).stl / servo_controller_mount.stl
│   └── modified_base_arm.stl
│
├── Assembly_Steps_and_Structure_Diagram/
│   ├── Assembly_Steps.md              # 分步装配教程（中英双语）
│   ├── arm_disassembly.mp4            # 结构拆分演示视频
│   └── Images/                        # CAD 模型与装配实拍
│
├── Wiring_Diagram/
│   ├── Wiring_diagram.png             # 完整接线图
│   └── Wiring_diagram.psd             # 可编辑源文件
│
├── Set_Servo_ID/
│   ├── Set_Servo_ID.md                # 舵机 ID 设置教程
│   └── Toolkit_FD1.9.8.5.zip          # 飞特 FTServo Debug 调试工具
│
├── images_materials/                  # 物料与硬件实拍图
│
└── Code_Resources/                    # 软件：部署与遥操作
    ├── README.md (README_zh.md)       # 软件完整部署指南
    ├── LICENSE                        # Apache-2.0
    ├── config/
    │   ├── env.example                # 配置模板（bootstrap 会复制成 env）
    │   └── env                        # 本机配置（不入库）—— 唯一需要改的文件
    ├── scripts/
    │   ├── a1_bootstrap.sh            # 板端：apt → uv → clone lerobot → sync → 瘦身 → 自检
    │   ├── a1_slim_venv.sh            # 板端：venv 瘦身（CUDA torch → CPU torch）
    │   ├── a1_detect.sh               # 板端：探测串口 / 相机
    │   ├── a1_calibrate.sh/.py        # 板端：follower 校准引导
    │   ├── a1_host.sh                 # 板端：start / stop / status / log / release-torque
    │   ├── a1_host.py                 # 板端：host 启动器（读取 config/env）
    │   ├── win_bootstrap.ps1          # 电脑端：环境准备 + COM 探测 + 自检
    │   ├── win_calibrate.ps1          # 电脑端：leader 校准引导
    │   ├── teleop.ps1                 # 电脑端：遥操作入口（-Keyboard / -Rerun）
    │   ├── zero_align.ps1             # 电脑端：一条命令零点对齐
    │   ├── teleoperate.py             # 上游衍生：遥操作客户端
    │   ├── teleoperate_keyboard_only.py  # 纯键盘遥操作
    │   ├── align_leader_to_follower.py   # 零点对齐算法
    │   ├── measure_offset_once.py        # 只读测角偏差
    │   ├── release_torque.py             # 释放舵机扭矩
    │   └── _env.py / _env.ps1            # config/env 读取器（sh/py/ps 共用）
    ├── docs/
    │   └── troubleshooting.md         # 20+ 条实测踩坑表（板端/连接/校准/维护）
    └── upstream/
        └── lerobot-main/              # lerobot 源码快照（只读参考，不参与运行）
```

---

## 快速开始 —— 三个阶段

一块新板卡 + 一台新电脑，`git clone` 之后**按顺序照着做**。每一步都写了「命令 → 预期结果」，看到预期结果再进下一步。

| 阶段 | 做什么 | 命令 | 完成的标志 |
| --- | --- | --- | --- |
| **T1** | 板卡环境 + 校准 follower + 启动 host | `a1_bootstrap.sh` → `a1_detect.sh` → `a1_calibrate.sh` → `a1_host.sh start` | 打印 `[ok] host 就绪（ZMQ 端口 5555 已监听）` |
| **T2** | 电脑环境 + 键盘遥控底盘 | `win_bootstrap.ps1` → `teleop.ps1 -Keyboard` | 按 `w`/`a`/`s`/`d` 底盘能走 |
| **T3** | 接 leader 臂：校准 + 零点对齐 + 拖臂遥操作 | `win_calibrate.ps1` → `zero_align.ps1` → `teleop.ps1` | 拖 leader 臂，follower 同步跟着动 |

> 路径约定：T1 的 `sh Code_Resources/scripts/...` 在**板卡**上、已 `cd ~/lekiwi-rhinopi-a1`（= `/home/aidlux/lekiwi-rhinopi-a1`）执行；
> T2/T3 的 `powershell ... Code_Resources\scripts\...` 在**电脑**上、已 `cd C:\lekiwi-rhinopi-a1` 执行。

### T1 · 板卡端：搭建 host 环境

**① 查板卡 IP**（记下来，T2 要填进电脑端的 `BOARD_IP`）

```bash
hostname -I        # 形如 192.168.112.249
```

**② 克隆仓库**

```bash
ssh aidlux@<BOARD_IP>
git clone https://github.com/XIZAINB/lekiwi-Rhinopi-A1.git ~/lekiwi-rhinopi-a1
cd ~/lekiwi-rhinopi-a1              # ~ = /home/aidlux → 实际路径 /home/aidlux/lekiwi-rhinopi-a1
```

结果：`ls Code_Resources/scripts` 能看到 `a1_bootstrap.sh` / `a1_detect.sh` / `a1_calibrate.sh` / `a1_host.sh`。

**③ 一次性搭环境**（可重复执行，3~5 分钟）

```bash
sh Code_Resources/scripts/a1_bootstrap.sh
```

结果：依次打印 `== 1/7 ==` ~ `== 7/7 ==`，中间出现 `[ok] 依赖安装完成`、`[ok] lerobot 可导入`，最后打印 `== 下一步 ==`。
`7/7 自检` 里的 `[!]`（缺 `CAMERA_WRIST` / 缺校准文件 / `host 未运行`）此时**属正常**——正是后面几步要做的。
脚本还会自动生成 `Code_Resources/config/env`（从 `env.example` 复制）并把 lerobot 克隆到 `~/lerobot`。

> 脚本会自动做「瘦身」：CUDA 版 torch → CPU 版，清掉 `nvidia`/`cuda`/`triton`
>（venv 从约 4.7 GB 降到约 848 MB）。跳过瘦身：`SLIM_VENV=0 sh Code_Resources/scripts/a1_bootstrap.sh`。

**④ 探测串口 / 相机，拿到要填的值**

```bash
sh Code_Resources/scripts/a1_detect.sh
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

**⑤ 改 `Code_Resources/config/env` —— 板端只改这 2 项（④ 第 6 段已自动回填，成功可跳过）**

```bash
vi Code_Resources/config/env
```

| 要改的键 | 改成什么 | 值从哪来 |
| --- | --- | --- |
| `ROBOT_PORT` | 舵机总线串口；模板默认 `/dev/ttyACM0`，**犀牛派 A1 实测是 `/dev/ttyCH343USB0`** | ④ `a1_detect.sh` 第 1 段列出的实际设备（第 5 段的建议值直接照抄） |
| `CAMERA_WRIST` | 腕部相机 `/dev/v4l/by-id/...` 别名；**留空 = 不启用相机** | ④ `a1_detect.sh` 第 5 段的建议值（第 4 段能看到每个 video 的 by-id 对应关系） |

板端**不用改**的：`BOARD_IP` / `BOARD_USER` / `LEADER_PORT`（这些是电脑端用的，每台机器各有自己的 `config/env`）、
`ROBOT_ID`（默认 `my_kiwi`）、`CONNECTION_TIME_S`（保持 `3600`，别改回上游默认的 30）。

**⑥ 校准 follower 臂**（第一次必做；交互式，需要人在旁边；**底盘电池先上电**）

「校准」就是执行这一条命令，脚本会一步步提示怎么摆臂：

```bash
sh Code_Resources/scripts/a1_calibrate.sh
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

已有校准文件时再跑会自动跳过；要重校：`sh Code_Resources/scripts/a1_calibrate.sh --recalibrate`。
**校准完只需接着做 ⑦ 起 host**；若后面接了 leader 臂（T3），任意一侧重新校准后必须重跑 `zero_align.ps1` 做零点对齐。

**⑦ 启动 host**

```bash
sh Code_Resources/scripts/a1_host.sh start
```

结果：打印 `[ok] host 就绪（ZMQ 端口 5555 已监听）` 即成功（判据是端口监听，不看日志文案）。

常用配套：

```bash
sh Code_Resources/scripts/a1_host.sh status           # 进程 + 日志尾部
sh Code_Resources/scripts/a1_host.sh log              # tail -f
sh Code_Resources/scripts/a1_host.sh stop             # 停止（扭矩保持）
sh Code_Resources/scripts/a1_host.sh release-torque   # 手动摆臂前先释放扭矩
```

> **先给底盘电池上电！** 舵机与轮子由底盘电池供电，USB 不给舵机供电。
> 未上电时 host 会报 `Missing motor IDs: 1~9`。

### T2 · 电脑端：环境准备 + 键盘遥控

**① 克隆仓库**

```powershell
git clone https://github.com/XIZAINB/lekiwi-Rhinopi-A1.git C:\lekiwi-rhinopi-a1
cd C:\lekiwi-rhinopi-a1
```

**② 一次性搭环境**（可重复执行）

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\win_bootstrap.ps1
```

结果：依次打印 `== 1/7 ==` ~ `== 7/7 ==`，中间出现 `[ok] checkout: 53feaef ...`、`[ok] 依赖安装完成`、`[ok] lerobot 可导入`；
`5/7 串口设备` 会把候选 leader 串口自动写进 `config\env` 的 `LEADER_PORT`；
末尾 `[!]`（`BOARD_IP 还是示例值`、`缺少 leader 校准文件`）**属正常**，往下走即可。

**③ 改 `Code_Resources\config\env` —— 电脑端只改这 2 项（`LEADER_PORT` 一般已自动填好）**

```powershell
notepad Code_Resources\config\env
```

| 要改的键 | 改成什么 | 值从哪来 |
| --- | --- | --- |
| `BOARD_IP` | 板卡实际 IP，如 `192.168.112.249` | 板卡上 `hostname -I` 的输出（T1 ①） |
| `BOARD_USER` | 板卡 SSH 用户名，默认 `aidlux` | AidLux 系统是 `aidlux`；Ubuntu 系统填板上用户名 |
| `LEADER_PORT` | leader 臂串口，如 `COM37` | ② 的 `5/7 串口设备` 自动探测写入；也可 `win_bootstrap.ps1 -DetectOnly` 查看 |

电脑端**不用改**的：`LEROBOT_DIR` / `LEROBOT_COMMIT`（默认即锁定版本）、`CAMERA_WRIST` / `ROBOT_PORT`（板端用的）。
板卡与电脑需在**同一网段**（路由器不要开 AP 隔离）。

**④ 纯键盘验证底盘 / 相机**（不需要 leader 臂）

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1 -Keyboard
```

结果：连上 host 后出现按键提示，按 `w/a/s/d` 底盘能动，`Ctrl+C` 退出。

| 按键 | 动作 |
| --- | --- |
| `w` / `s` | 前进 / 后退 |
| `a` / `d` | 左移 / 右移 |
| `z` / `x` | 原地左转 / 右转 |
| `r` / `f` | 加速 / 减速（0.1 / 0.2 / 0.3 m/s） |
| `Ctrl+C` | 退出（底盘由 host 看门狗 0.5 s 内自动停） |

> 想同时看腕部相机画面，加 `-Rerun`：`teleop.ps1 -Keyboard -Rerun`。

### T3 · 接 leader 臂：校准、零点对齐、拖臂遥操作

**① 确认 leader 串口**

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\win_bootstrap.ps1 -DetectOnly
```

结果：打印 `[ok] 候选 leader 串口：COMxx`；与 `config\env` 的 `LEADER_PORT` 不一致就改它（换 USB 口后会变）。

**② 校准 leader 臂**（交互式，按提示摆臂并按回车）

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\win_calibrate.ps1
```

结果：打印 `[ok] 校准文件：C:\Users\<你>\.cache\huggingface\lerobot\calibration\teleoperators\so_leader\my_awesome_leader_arm.json`。

「中间位姿」参考（和 follower 校准时摆法一致，`zero_align.ps1` 才容易对上）：shoulder_pan 朝正前 / shoulder_lift 竖直向上 / elbow_flex 小臂水平 / wrist_flex 水平 / wrist_roll 随意 / gripper 半开。

**③ 零点对齐**（自动：SSH 停 host、松扭矩 → 提示把两臂摆成同一姿势 → 重启 host → 测差/对齐/复测）

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\zero_align.ps1
```

结果：最后打印 `[ok] 对齐完成且残差在 1° 内`。

**④ 遥操作 —— 拖 leader 臂控制 follower**

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1
```

结果：拖 leader 臂，follower 跟着动；`Ctrl+C` 退出。

> **任意一侧重新校准过，都必须重跑 `zero_align.ps1`**，否则遥操作会出现固定角度偏差。

---

## 日常命令速查

| 目的 | 命令 |
| --- | --- |
| 启动 host | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh start"` |
| 停止 host | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh stop"` |
| 看日志 | `ssh aidlux@<IP> "tail -f ~/host.log"` |
| 释放扭矩 | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh release-torque"` |
| 键盘遥控 | `powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1 -Keyboard -Rerun` |
| leader 遥控 | `powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1` |
| 重新对齐 | `powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\zero_align.ps1` |
| 重启 host（先停再起） | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh stop && sh Code_Resources/scripts/a1_host.sh start"` |

---

## 关掉之后怎么再启动

环境准备（bootstrap）与校准**只做一次**。之后每次重启，**顺序不能反：先板卡 host，后电脑遥操作**。

**情形 A · 只关了电脑端** —— host 还在板卡上跑，直接重连 `teleop.ps1` 即可。

**情形 B · host 也停了**（跑过 stop / 板卡重启过 / 1 小时存活时间到了）：

```powershell
ssh aidlux@192.168.112.249 "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh start"
```

**情形 C · 板卡断电 / IP 变了（DHCP）** —— 先查 IP，再改电脑端 `Code_Resources\config\env` 里的 `BOARD_IP`：

```bash
ssh aidlux@<IP> "hostname -I"
```

```powershell
Test-NetConnection <BOARD_IP> -Port 5555
```

关掉再开，哪些要重做：

- **底盘电池上电** —— USB 不给舵机供电。
- **`a1_host.sh start`** —— host 不是 systemd 服务，不随开机自启。
- 校准 / 零点对齐 / 配置 —— **不用**重做，除非拆装过舵机或改了舵机 ID。

建议的关闭顺序：电脑端 `Ctrl+C` → （可选）板端停 host → 断底盘电池。

---

## 配置项（config/env）

一份文件，shell / Python / PowerShell 共用。配好之后一般只需要改它。

| 键 | 默认 | 说明 |
| --- | --- | --- |
| `BOARD_IP` | — | 板卡 IP |
| `BOARD_USER` | `aidlux` | SSH 用户 |
| `BOARD_REPO` | `$HOME/lekiwi-rhinopi-a1/Code_Resources` | 板上的本仓库路径（`zero_align.ps1` SSH 停/起 host 时用） |
| `LEROBOT_COMMIT` | `53feaef37b67e8f4c23b6953e880ff535e39d6fe` | 固定的 lerobot commit，必须写完整 40 位 SHA（两端必须一致） |
| `ROBOT_ID` | `my_kiwi` | follower 校准 ID（板端） |
| `ROBOT_PORT` | `/dev/ttyACM0`（犀牛派 A1 为 `/dev/ttyCH343USB0`） | 舵机总线串口（板端）；以 `a1_detect.sh` 第 5 段建议值为准 |
| `CAMERA_WRIST` | 空 | 腕部相机；**留空 = 不启用相机** |
| `ZMQ_CMD_PORT` / `ZMQ_OBS_PORT` | `5555 / 5556` | ZMQ 端口 |
| `CONNECTION_TIME_S` | `3600` | host 存活时间（默认 30 s 会自动退出） |
| `LEADER_PORT` | `COM11` | leader 串口（电脑端） |
| `LEADER_ID` | `my_awesome_leader_arm` | leader 校准 ID |
| `SLIM_VENV` | `1` | 板端 venv 瘦身；`0` 关闭 |
| `SHOW_RERUN` | `0` | `1` = 默认弹 rerun 可视化窗口 |
| `ARM_HOLD_*` | — | 纯键盘模式机械臂滤波（死区 / EMA / 坏包拒绝） |

> 想临时覆盖某个值：直接设同名环境变量即可，
> 如 `ROBOT_PORT=/dev/ttyACM1 sh Code_Resources/scripts/a1_host.sh start`。

---

## 排障

先看 [`Code_Resources/docs/troubleshooting.md`](Code_Resources/docs/troubleshooting.md) —— 四大类
（板端 host / 电脑端连接 / 校准与零点对齐 / 维护）共 40 条实测踩坑。最常见几条：

- **连不上 host**（`Timeout waiting for LeKiwi Host to connect`）：host 没起 / IP 变了 / 不同网段 / 路由器开了 AP 隔离。用 `Test-NetConnection <IP> -Port 5555` 检查。
- **`Missing motor IDs: 1~9`**：底盘电池没上电。
- **host 30 秒后自己退出**：`CONNECTION_TIME_S` 必须是 3600（上游默认 30）。
- **相机能开但读不到帧**：板载 ISP 管理节点占了 `video0`；跑 `a1_detect.sh`，用 `/dev/v4l/by-id/` 别名回填 `CAMERA_WRIST`。
- **遥操作出现固定角度偏差**：任何一侧重新校准后重跑 `zero_align.ps1`。
- **`7/7 自检` 报 `[!] 未找到 /dev/ttyACM0`**：犀牛派 A1 的 ch343 厂商驱动节点是 **`/dev/ttyCH343USB0`**（没有 `/dev/ttyACM*`）；跑 `a1_detect.sh` 会自动回填 `ROBOT_PORT` / `CAMERA_WRIST` 并检查 `dialout` 组权限。
- **串口 `Permission denied`**：`sudo usermod -aG dialout aidlux` 后重新 SSH 登录（或 `newgrp dialout`）。
- **`a1_calibrate.sh` 报 `Could not connect on port ...` / `There is no status packet!`**：host 占着串口（新版脚本会自动停）/ 底盘电池没上电 / 串口名不对。
- **`zero_align.ps1` 报 `Magnitude ... exceeds 2047` 或某关节偏差 > 20°**：两侧校准「中间位姿」不一致（`wrist_flex` 要水平）→ 重校对应侧后重摆姿势再对齐。

---

## 实测版本与已知限制

实测环境（2026-10-30）：犀牛派 RhinoPi A1（Ubuntu 24.04.3 / aarch64）+ Windows 11 + SO100 leader 臂。

| 组件 | 版本 |
| --- | --- |
| lerobot | commit `53feaef` |
| Python（板端） | 3.12.3（由 `uv` 管理） |
| torch（板端） | `2.8.0+cpu`（瘦身后） |
| 板端 venv 体积 | 848 MB（瘦身前 4.7 GB） |
| 零点对齐 | 对齐前最大偏差 12.48° → 对齐后**残差 0.13°** |

已知限制：不含数据集录制/训练/评估（上游 lerobot 已覆盖，本仓库只做到遥操作）；只验证过腕部单相机；
只实测过 Windows 控制端；校准文件是每台机器独有的，**不会随仓库分发**。

---

## 许可证

Apache-2.0（见 [Code_Resources/LICENSE](Code_Resources/LICENSE)）。lerobot 为 Apache-2.0；硬件设计属于 SIGRobotics-UIUC/LeKiwi。

英文版：[README.md](README.md)
