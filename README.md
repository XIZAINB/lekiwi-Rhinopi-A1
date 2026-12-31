# LeKiwi_A1 — Mobile Manipulator (LeRobot)

> LeKiwi is an open-source **mobile manipulator robot**: a 3-omniwheel differential chassis carrying a 6-DOF robotic arm with a soft gripper, driven by 9 FEETECH STS3215 bus servos. It runs the [LeRobot](https://github.com/huggingface/lerobot) software stack on a **RhinoPi A1** (ARM64) board and is teleoperated from a Windows PC, either with a leader arm (SO100) or pure keyboard control.

![cover](cover1.jpg)

![Demo GIF: keyboard teleoperation and leader-arm dragging](lekiwi-demo.gif)

---

## Table of Contents

- [What's in This Repository](#whats-in-this-repository)
- [Hardware Overview](#hardware-overview)
- [Repository Structure](#repository-structure)
- [Quick Start — 3 Stages](#quick-start--3-stages)
  - [T1 · Board Side: Setup the Host](#t1--board-side-setup-the-host)
  - [T2 · PC Side: Environment + Keyboard Teleop](#t2--pc-side-environment--keyboard-teleop)
  - [T3 · Leader Arm: Calibrate, Zero-Align & Teleoperate](#t3--leader-arm-calibrate-zero-align--teleoperate)
- [Daily Command Cheat Sheet](#daily-command-cheat-sheet)
- [Restarting After Shutdown](#restarting-after-shutdown)
- [Configuration (config/env)](#configuration-configenv)
- [Troubleshooting](#troubleshooting)
- [Tested Versions & Limitations](#tested-versions--limitations)
- [License](#license)

---

## What's in This Repository

This repository assembles everything needed to build and run a LeKiwi robot:

| Area | Contents |
| --- | --- |
| **Hardware** | [BOM](BOM.md), [3D-printable parts](3D_Printing_Models/), [assembly guide](Assembly_Steps_and_Structure_Diagram/Assembly_Steps.md), [wiring diagram](Wiring_Diagram/Wiring_diagram.png), [servo ID setup](Set_Servo_ID/Set_Servo_ID.md), joint-name reference ([URDF_JOINT_NAMES.md](URDF_JOINT_NAMES.md)) |
| **Software** | Deployment/teloperation scripts for the board host and the PC control end (see [Code_Resources/](Code_Resources/README.md)) |

> The software part ([`Code_Resources/`](Code_Resources/README.md)) is derived from the upstream
> [`lekiwi-Rhinopi-A1`](https://github.com/XIZAINB/lekiwi-Rhinopi-A1) deployment repo: one-command environment setup,
> host control, calibration and zero-alignment helpers, and keyboard-only teleoperation.
> It does **not** fork or modify the lerobot source — `upstream/lerobot-main/` is a read-only snapshot for reference.

---

## Hardware Overview

- **Compute**: RhinoPi A1 (APLUX, ARM64 / AidLux or Ubuntu 24.04.3) — runs the lerobot host.
- **Base**: 3× 4-inch (100 mm) omniwheels, each driven by an STS3215 servo (IDs **7–9**).
- **Arm**: 6-DOF arm with soft gripper, 6× STS3215 servos (IDs **1–6**), plus 2× servo driver boards (12 V external power).
- **Power**: 2× 12 V 5 A Li-ion battery packs (one for base + arm, one for the RhinoPi A1; no step-down regulator needed).
- **Sense**: USB wrist camera (optional, disabled by default), leader arm SO100 for teleoperation.
- **Control end**: Windows 10/11 PC (PowerShell 5.1) — teleoperation client.

Full part list with purchase links: [BOM.md](BOM.md).
3D-printed STL parts: [3D_Printing_Models/](3D_Printing_Models/).
Detailed assembly: [Assembly_Steps_and_Structure_Diagram/Assembly_Steps.md](Assembly_Steps_and_Structure_Diagram/Assembly_Steps.md).

> **Servo ID must be set before use** (arm 1–6 from base to gripper; base 7–9 counterclockwise).
> See [Set_Servo_ID/Set_Servo_ID.md](Set_Servo_ID/Set_Servo_ID.md) for the FEETECH FTServo Debug (FD) tool workflow.

---

## Repository Structure

```
lekiwi-rhinopi-a1/
├── README.md                          # This quick-start guide
├── BOM.md                             # Bill of materials with purchase links
├── URDF_JOINT_NAMES.md                # Joint-name mapping between LeRobot and the URDF
├── cover1.jpg / cover2.jpg            # Project cover images
├── lekiwi-demo.gif                    # Demo GIF (shown at the top)
├── Demonstration.mp4                  # Demo video of the finished robot
│
├── 3D_Printing_Models/                # STL files for 3D printing
│   ├── Arm.stl / Claw.stl             # Arm & soft-gripper parts
│   ├── base_plate_layer1/2.stl        # Chassis plates
│   ├── drive_motor_mount(_v2).stl     # Wheel drive mounts
│   ├── Wheel_Connector.stl / servo_wheel_hub.stl
│   ├── base_camera_mount.stl / wrist_camera_mount.stl
│   ├── jetson_holder.stl / pi_case_top|bottom.stl
│   ├── battery_mount(_eu).stl / servo_controller_mount.stl
│   └── modified_base_arm.stl
│
├── Assembly_Steps_and_Structure_Diagram/
│   ├── Assembly_Steps.md              # Step-by-step assembly guide (EN + 中文)
│   ├── arm_disassembly.mp4            # Disassembly demo video
│   └── Images/                        # CAD model, assembly photos
│
├── Wiring_Diagram/
│   ├── Wiring_diagram.png             # Full wiring diagram
│   └── Wiring_diagram.psd             # Editable source
│
├── Set_Servo_ID/
│   ├── Set_Servo_ID.md                # How to set servo IDs with the FD tool
│   └── Toolkit_FD1.9.8.5.zip          # FEETECH FTServo Debug toolkit
│
├── images_materials/                  # BOM & hardware photos
│
└── Code_Resources/                    # Software: deployment & teleoperation
    ├── README.md (README_zh.md)       # Full software deployment guide
    ├── LICENSE                        # Apache-2.0
    ├── config/
    │   ├── env.example                # Config template (copied to env by bootstrap)
    │   └── env                        # Local config (gitignored) — the only file to edit
    ├── scripts/
    │   ├── a1_bootstrap.sh            # Board: apt → uv → clone lerobot → sync → slim → self-check
    │   ├── a1_slim_venv.sh            # Board: slim venv (CUDA torch → CPU torch)
    │   ├── a1_detect.sh               # Board: detect serial port / camera
    │   ├── a1_calibrate.sh/.py        # Board: follower-arm calibration guide
    │   ├── a1_host.sh                 # Board: start / stop / status / log / release-torque
    │   ├── a1_host.py                 # Board: host launcher (reads config/env)
    │   ├── win_bootstrap.ps1          # PC: environment setup + COM detection + self-check
    │   ├── win_calibrate.ps1          # PC: leader-arm calibration guide
    │   ├── teleop.ps1                 # PC: teleoperation entry (-Keyboard / -Rerun)
    │   ├── zero_align.ps1             # PC: one-command zero alignment
    │   ├── teleoperate.py             # Upstream-derived teleoperation client
    │   ├── teleoperate_keyboard_only.py  # Keyboard-only teleoperation
    │   ├── align_leader_to_follower.py   # Zero-alignment algorithm
    │   ├── measure_offset_once.py        # Read-only offset measurement
    │   ├── release_torque.py             # Release arm torque
    │   └── _env.py / _env.ps1            # config/env readers (shared)
    ├── docs/
    │   └── troubleshooting.md         # 20+ tested pitfalls (board/connection/calibration/maintenance)
    └── upstream/
        └── lerobot-main/              # lerobot source snapshot (read-only reference, not used at runtime)
```

---

## Quick Start — 3 Stages

A fresh board + a fresh PC, right after `git clone`: **just follow the steps in order**. Every step shows the command and the expected result — continue only after you see it.

| Stage | What it does | Commands | Done when |
| --- | --- | --- | --- |
| **T1** | Board environment + calibrate follower + start host | `a1_bootstrap.sh` → `a1_detect.sh` → `a1_calibrate.sh` → `a1_host.sh start` | prints `[ok] host 就绪（ZMQ 端口 5555 已监听）` |
| **T2** | PC environment + keyboard control of base | `win_bootstrap.ps1` → `teleop.ps1 -Keyboard` | pressing `w`/`a`/`s`/`d` moves the base |
| **T3** | Connect leader arm: calibrate + zero-align + drag-to-teleoperate | `win_calibrate.ps1` → `zero_align.ps1` → `teleop.ps1` | the follower mirrors the leader arm |

> Path convention: T1 `sh Code_Resources/scripts/...` runs **on the board** after `cd ~/lekiwi-rhinopi-a1` (= `/home/aidlux/lekiwi-rhinopi-a1`);
> T2/T3 `powershell ... Code_Resources\scripts\...` runs **on the PC** after `cd C:\lekiwi-rhinopi-a1`.

### T1 · Board Side: Setup the Host

**① Get the board IP** (note it down — you will fill it into `BOARD_IP` on the PC in T2)

```bash
hostname -I        # e.g. 192.168.112.249
```

**② Clone the repo**

```bash
ssh aidlux@<BOARD_IP>
git clone https://github.com/XIZAINB/lekiwi-Rhinopi-A1.git ~/lekiwi-rhinopi-a1
cd ~/lekiwi-rhinopi-a1              # ~ = /home/aidlux -> /home/aidlux/lekiwi-rhinopi-a1
```

Expected: `ls Code_Resources/scripts` shows `a1_bootstrap.sh` / `a1_detect.sh` / `a1_calibrate.sh` / `a1_host.sh`.

**③ One-time environment setup** (re-runnable, ~3–5 min)

```bash
sh Code_Resources/scripts/a1_bootstrap.sh
```

Expected: prints `== 1/7 ==` … `== 7/7 ==`, including `[ok] 依赖安装完成` and `[ok] lerobot 可导入`, and ends with `== 下一步 ==`.
The `[!]` lines in `7/7 自检` (missing `CAMERA_WRIST` / missing calibration file / `host 未运行`) are **normal at this point** — they are exactly what the next steps do.
The script also auto-generates `Code_Resources/config/env` (copied from `env.example`) and clones lerobot into `~/lerobot`.

> The bootstrap automatically "slims" the venv: CUDA torch → CPU torch, stripping `nvidia`/`cuda`/`triton`
> (venv drops from ~4.7 GB to ~848 MB). Skip with `SLIM_VENV=0 sh Code_Resources/scripts/a1_bootstrap.sh`.

**④ Probe serial port / camera to get the values to fill in**

```bash
sh Code_Resources/scripts/a1_detect.sh
```

Expected: the last section gives suggested values (the port name depends on the board):

```
== 5. 建议写入 config/env 的值 ==
  ROBOT_PORT=/dev/ttyCH343USB0                              # 第 1 段检测到的实际串口
  CAMERA_WRIST=/dev/v4l/by-id/usb-...-video-index0          # 第 4 段标「可采集」的那个
```

- Section 1 lists the servo-bus serial port: plain Linux uses `/dev/ttyACM0`; **Rhino Pi A1 (WCH ch343 vendor driver) uses `/dev/ttyCH343USB0`** (no `/dev/ttyACM*`, no `/dev/serial/by-id/`); if there are several, unplug/replug to tell them apart
- Section 2 checks serial permissions: expect `[ok] 当前用户 xxx 在 dialout 组`; if `[!]`, run `sudo usermod -aG dialout aidlux` then re-login over SSH (or `newgrp dialout`)
- Section 3/4: lists `/dev/v4l/by-id/` aliases and tries each `/dev/video*` (each video shows its by-id alias next to it; the one marked 可采集 is the working one)
- Section 5 **directly prints `CAMERA_WRIST=...`**; **no camera → leave it blank (= camera disabled)**
- Section 6 **writes both values back into `config/env` automatically** (`ROBOT_PORT` / `CAMERA_WRIST`, only those two lines are touched); once you see `[ok] 已回填 config/env: ...` the config is done — **step ⑤ below can be skipped**
- Section 7 prints the **verdict**: `[ok] 环境就绪` means devices were detected and written to `config/env`; if not ready (serial missing / not in `dialout` group) it lists what to check and exits with code 1 — fix and re-run

**⑤ Edit `Code_Resources/config/env` — only 2 keys on the board side (section 6 auto-filled it; skip if you saw `[ok]`)**

```bash
vi Code_Resources/config/env
```

| Key | Set to | Where the value comes from |
| --- | --- | --- |
| `ROBOT_PORT` | servo bus port; template default `/dev/ttyACM0`, **Rhino Pi A1 measured as `/dev/ttyCH343USB0`** | the device listed in ④ `a1_detect.sh` section 1 (copy the section 5 suggestion) |
| `CAMERA_WRIST` | wrist camera `/dev/v4l/by-id/...` alias; **blank = camera disabled** | the suggestion printed in ④ `a1_detect.sh` section 5 (section 4 shows which video maps to which by-id) |

Not needed on the board side: `BOARD_IP` / `BOARD_USER` / `LEADER_PORT` (PC side; each machine has its own `config/env`),
`ROBOT_ID` (default `my_kiwi`), `CONNECTION_TIME_S` (keep `3600`; don't revert to the upstream default 30).

**⑥ Calibrate the follower arm** (first time only; interactive — a human is needed; **power on the base battery first**)

"Calibration" means running this one command; the script walks you through the poses:

```bash
sh Code_Resources/scripts/a1_calibrate.sh
```

Flow (**6 arm joints + gripper**; the 3 wheels need no posing; prompts are in Chinese, joint by joint):
  ① "middle pose" → Enter (sets the zero): put all 6 arm joints at the centre of their range
     (shoulder_pan forward / shoulder_lift straight up / elbow_flex horizontal / wrist_flex level / wrist_roll anywhere / gripper half open)
  ② sweep ranges → Enter: for the 5 joints other than wrist_roll/wheels, move each slowly from one hard stop to the other and back
     (shoulder_pan left↔right, shoulder_lift lowest↔highest, elbow_flex straight↔folded, wrist_flex down↔up, gripper open↔closed)
  ③ auto verification: prints per-joint range (°) + reads back the motor registers; prints `[ok] 校准有效` only when all pass; otherwise lists the suspicious joints and exits 1
Expected: prints `[ok] 校准有效：9 个关节量程正常，校准文件与舵机寄存器一致` and the calibration file path
      `~/.cache/huggingface/lerobot/calibration/robots/lekiwi/my_kiwi.json`

> `a1_calibrate.sh` automatically stops the host first if it is still running (the host holds the serial port); remember to start it again in ⑦.

It is skipped automatically when the file exists; force with `--recalibrate`:
`sh Code_Resources/scripts/a1_calibrate.sh --recalibrate`.
**After calibration just continue with ⑦ start host**; if you later attach the leader arm (T3), re-running `zero_align.ps1` is mandatory after any recalibration.

**⑦ Start the host**

```bash
sh Code_Resources/scripts/a1_host.sh start
```

Expected: `[ok] host 就绪（ZMQ 端口 5555 已监听）` (readiness is judged by the port listening, not log text).

Helper commands:

```bash
sh Code_Resources/scripts/a1_host.sh status           # process + log tail
sh Code_Resources/scripts/a1_host.sh log              # tail -f
sh Code_Resources/scripts/a1_host.sh stop             # stop (torque stays engaged)
sh Code_Resources/scripts/a1_host.sh release-torque   # release torque before moving the arm by hand
```

> **Power on the base battery first!** Servos and wheels are powered by the base battery, not USB.
> Without power, the host reports `Missing motor IDs: 1~9`.

### T2 · PC Side: Environment + Keyboard Teleop

**① Clone the repo**

```powershell
git clone https://github.com/XIZAINB/lekiwi-Rhinopi-A1.git C:\lekiwi-rhinopi-a1
cd C:\lekiwi-rhinopi-a1
```

**② One-time environment setup** (re-runnable)

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\win_bootstrap.ps1
```

Expected: prints `== 1/7 ==` … `== 7/7 ==`, including `[ok] checkout: 53feaef ...`, `[ok] 依赖安装完成`, `[ok] lerobot 可导入`;
`5/7 串口设备` writes the detected leader COM port into `config\env` (`LEADER_PORT`);
the trailing `[!]` notes (`BOARD_IP 还是示例值`, `缺少 leader 校准文件`) are **normal** — keep going.

**③ Edit `Code_Resources\config\env` — only 2 keys on the PC side (`LEADER_PORT` is usually auto-filled)**

```powershell
notepad Code_Resources\config\env
```

| Key | Set to | Where the value comes from |
| --- | --- | --- |
| `BOARD_IP` | the board's actual IP, e.g. `192.168.112.249` | output of `hostname -I` on the board (T1 ①) |
| `BOARD_USER` | board SSH user, default `aidlux` | `aidlux` for AidLux images; your board user for Ubuntu |
| `LEADER_PORT` | leader arm COM port, e.g. `COM37` | auto-detected by ② step `5/7 串口设备`; or check with `win_bootstrap.ps1 -DetectOnly` |

Not needed on the PC side: `LEROBOT_DIR` / `LEROBOT_COMMIT` (defaults are the pinned version), `CAMERA_WRIST` / `ROBOT_PORT` (board-side).
Board and PC must be **on the same subnet** (no router AP isolation).

**④ Verify base / camera with keyboard-only control** (no leader arm needed)

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1 -Keyboard
```

Expected: once connected to the host you get key prompts; pressing `w/a/s/d` moves the base; `Ctrl+C` exits.

| Key | Action |
| --- | --- |
| `w` / `s` | Forward / backward |
| `a` / `d` | Strafe left / right |
| `z` / `x` | Turn left / right in place |
| `r` / `f` | Speed up / slow down (0.1 / 0.2 / 0.3 m/s) |
| `Ctrl+C` | Exit (base auto-stops via host watchdog within 0.5 s) |

> To also view the wrist camera feed, add `-Rerun`: `teleop.ps1 -Keyboard -Rerun`.

### T3 · Leader Arm: Calibrate, Zero-Align & Teleoperate

**① Confirm the leader serial port**

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\win_bootstrap.ps1 -DetectOnly
```

Expected: prints `[ok] 候选 leader 串口：COMxx`; if it differs from `LEADER_PORT` in `config\env`, update it (it changes with the USB port).

**② Calibrate the leader arm** (interactive — follow the prompts, press Enter manually)

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\win_calibrate.ps1
```

Expected: prints `[ok] 校准文件：C:\Users\<you>\.cache\huggingface\lerobot\calibration\teleoperators\so_leader\my_awesome_leader_arm.json`.

Reference "middle pose" (pose it the same way as when calibrating the follower so `zero_align.ps1` can match): shoulder_pan forward / shoulder_lift straight up / elbow_flex horizontal / wrist_flex level / wrist_roll anywhere / gripper half open.

**③ Zero alignment** (automatic: SSH stop host, release torque → prompt to pose both arms identically → restart host → measure/align/re-verify)

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\zero_align.ps1
```

Expected: ends with `[ok] 对齐完成且残差在 1° 内`.

**④ Teleoperate — drag the leader arm to control the follower**

```powershell
powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1
```

Expected: the follower mirrors the leader arm; `Ctrl+C` exits.

> **After recalibrating either side, you MUST re-run `zero_align.ps1`**, otherwise teleoperation shows a fixed angular offset.

---

## Daily Command Cheat Sheet

| Purpose | Command |
| --- | --- |
| Start host | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh start"` |
| Stop host | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh stop"` |
| View logs | `ssh aidlux@<IP> "tail -f ~/host.log"` |
| Release torque | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh release-torque"` |
| Keyboard teleop | `powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1 -Keyboard -Rerun` |
| Leader teleop | `powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\teleop.ps1` |
| Re-align | `powershell -ExecutionPolicy Bypass -File Code_Resources\scripts\zero_align.ps1` |
| Restart host | `ssh aidlux@<IP> "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh stop && sh Code_Resources/scripts/a1_host.sh start"` |

---

## Restarting After Shutdown

The environment setup (bootstrap) and calibration only need to be done **once**. After that, on each restart, **order matters: start the board host first, then the PC teleoperation.**

**Case A · Only the PC side was shut down** — the host is still running on the board; just reconnect with `teleop.ps1`.

**Case B · The host is also stopped** (run `stop` / board rebooted / 1-hour lifetime expired):

```powershell
ssh aidlux@192.168.112.249 "cd ~/lekiwi-rhinopi-a1 && sh Code_Resources/scripts/a1_host.sh start"
```

**Case C · Board lost power / IP changed (DHCP)** — check the IP first, then update `BOARD_IP` in `Code_Resources\config\env`:

```bash
ssh aidlux@<IP> "hostname -I"
```

```powershell
Test-NetConnection <BOARD_IP> -Port 5555
```

What must be redone after restart:

- **Power the base battery** — USB doesn't power the servos.
- **`a1_host.sh start`** — the host is not a systemd service and does not auto-start on boot.
- Calibration / zero alignment / config — **no**, unless you replaced servos or changed server IDs.

Recommended shutdown order: `Ctrl+C` on PC → (optional) stop host on board → disconnect base battery.

---

## Configuration (config/env)

A single file shared by shell / Python / PowerShell. After setup, it's the only file you normally edit.

| Key | Default | Description |
| --- | --- | --- |
| `BOARD_IP` | — | Board IP |
| `BOARD_USER` | `aidlux` | SSH user |
| `BOARD_REPO` | `$HOME/lekiwi-rhinopi-a1/Code_Resources` | Repo path on the board (used by `zero_align.ps1` for SSH stop/start host) |
| `LEROBOT_COMMIT` | `53feaef37b67e8f4c23b6953e880ff535e39d6fe` | Pinned lerobot commit — full 40-char SHA required (must match on both ends) |
| `ROBOT_ID` | `my_kiwi` | Follower calibration ID (board side) |
| `ROBOT_PORT` | `/dev/ttyACM0` (`/dev/ttyCH343USB0` on Rhino Pi A1) | Servo-bus serial port (board side); trust `a1_detect.sh` section 5 |
| `CAMERA_WRIST` | empty | Wrist camera; **empty = camera disabled** |
| `ZMQ_CMD_PORT` / `ZMQ_OBS_PORT` | `5555 / 5556` | ZMQ ports |
| `CONNECTION_TIME_S` | `3600` | Host lifetime (default 30 s would auto-exit) |
| `LEADER_PORT` | `COM11` | Leader serial port (PC side) |
| `LEADER_ID` | `my_awesome_leader_arm` | Leader calibration ID |
| `SLIM_VENV` | `1` | Board venv slimming; `0` disables |
| `SHOW_RERUN` | `0` | `1` = open the rerun visualization window by default |
| `ARM_HOLD_*` | — | Keyboard-only arm filtering (deadband / EMA / bad-packet rejection) |

> Temporarily override any value with an environment variable of the same name,
> e.g. `ROBOT_PORT=/dev/ttyACM1 sh Code_Resources/scripts/a1_host.sh start`.

---

## Troubleshooting

Start with [`Code_Resources/docs/troubleshooting.md`](Code_Resources/docs/troubleshooting.md) — four categories
(board host / PC connection / calibration & zero alignment / maintenance) with 40 tested pitfalls. Top ones:

- **Host not reachable** (`Timeout waiting for LeKiwi Host to connect`): host not started / IP changed / different subnet / AP isolation. Check with `Test-NetConnection <IP> -Port 5555`.
- **`Missing motor IDs: 1~9`**: base battery not powered.
- **Host exits after 30 s**: `CONNECTION_TIME_S` must be 3600 (not the upstream default 30).
- **Camera opens but no frames**: ISP management node occupies `video0`; run `a1_detect.sh` and use a `/dev/v4l/by-id/` alias for `CAMERA_WRIST`.
- **Fixed angular offset in teleop**: re-run `zero_align.ps1` after any recalibration.
- **`7/7 自检` reports `[!] 未找到 /dev/ttyACM0`**: on Rhino Pi A1 the WCH ch343 vendor driver exposes **`/dev/ttyCH343USB0`** (no `/dev/ttyACM*`); run `a1_detect.sh` — it auto-fills `ROBOT_PORT` / `CAMERA_WRIST` and checks the `dialout` group.
- **Serial `Permission denied`**: `sudo usermod -aG dialout aidlux` then re-login over SSH (or `newgrp dialout`).
- **`a1_calibrate.sh` says `Could not connect on port ...` / `There is no status packet!`**: host still holds the port (the script now stops it first) / base battery off / wrong serial port.
- **`zero_align.ps1` says `Magnitude ... exceeds 2047` or a joint delta > 20°**: the two sides' calibration "middle poses" disagree (`wrist_flex` must be level) → recalibrate the offending side, re-pose and re-align.

---

## Tested Versions & Limitations

Tested environment (2026-10-30): RhinoPi A1 (Ubuntu 24.04.3 / aarch64) + Windows 11 + SO100 leader arm.

| Component | Version |
| --- | --- |
| lerobot | commit `53feaef` |
| Python (board) | 3.12.3 (managed by `uv`) |
| torch (board) | `2.8.0+cpu` (after slimming) |
| Board venv size | 848 MB (4.7 GB before slimming) |
| Zero alignment | 12.48° max offset before → **0.13° residual** after |

Known limitations: no dataset recording/training/evaluation (upstream lerobot covers this); only the wrist camera verified; only Windows control ends tested; calibration files are unique per robot and are **not** distributed with the repo.

---

## License

Apache-2.0 (see [Code_Resources/LICENSE](Code_Resources/LICENSE)). lerobot is Apache-2.0; the hardware design belongs to SIGRobotics-UIUC/LeKiwi.

Chinese version: [README_zh.md](README_zh.md)
