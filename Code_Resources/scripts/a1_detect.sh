#!/bin/sh
# 板卡端设备探测：舵机总线串口 + 摄像头节点，并给出可直接粘贴到 config/env 的建议值。
# 用法： sh scripts/a1_detect.sh
set -u

REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$REPO_DIR/config/env" ] && . "$REPO_DIR/config/env"
LEROBOT_DIR=${LEROBOT_DIR:-$HOME/lerobot}
PY="$LEROBOT_DIR/.venv/bin/python"

step() { printf '\n\033[36m== %s ==\033[0m\n' "$1"; }

# 舵机总线串口可能的名字：
#   /dev/ttyACM*       —— 通用 Linux（cdc-acm 驱动），如 /dev/ttyACM0
#   /dev/ttyCH343USB*  —— WCH ch343 厂商驱动（犀牛派 A1 实测），如 /dev/ttyCH343USB0
#   /dev/ttyUSB*       —— 其他 USB 串口芯片
find_ttys() {
    for pat in '/dev/ttyACM*' '/dev/ttyCH343USB*' '/dev/ttyUSB*'; do
        for dev in $pat; do
            [ -e "$dev" ] && echo "$dev"
        done
    done
}

step "1. 舵机总线串口（找 /dev/ttyACM*、/dev/ttyCH343USB*、/dev/ttyUSB*）"
TTYS=$(find_ttys)
if [ -n "$TTYS" ]; then
    for dev in $TTYS; do
        ls -l "$dev"
    done
    if [ "$(printf '%s\n' "$TTYS" | wc -l)" -gt 1 ]; then
        echo "  [!] 有多个串口设备，需要确认哪个是舵机总线（拔插对比一下）"
    fi
else
    echo "  (没找到任何 ttyACM / ttyCH343USB / ttyUSB 设备) —— 检查舵机转接板 USB 与底盘供电"
fi
if [ -e /dev/ttyCH343USB0 ]; then
    echo "  提示：/dev/ttyCH343USB0 是 WCH ch343 厂商驱动的命名（犀牛派 A1 常见）→ ROBOT_PORT 写它，不是 /dev/ttyACM0"
fi
echo "  USB 设备线索："
if command -v lsusb >/dev/null 2>&1; then
    lsusb 2>/dev/null | grep -iE 'qinheng|ch34|1a86|feetech' || echo "    (未匹配到 CH34x / 飞特设备)"
else
    echo "    (没有 lsusb 命令)"
fi

step "2. 串口读写权限（dialout 组）"
if id -nG 2>/dev/null | tr ' ' '\n' | grep -qx dialout; then
    echo "  [ok] 当前用户 $(id -un) 在 dialout 组"
else
    echo "  [!] 当前用户 $(id -un) 不在 dialout 组 —— 打开串口会 Permission denied"
    echo "      sudo usermod -aG dialout $(id -un) ，然后重新登录 SSH（或 newgrp dialout）生效"
fi
for dev in $TTYS; do
    if [ -r "$dev" ] && [ -w "$dev" ]; then
        echo "  [ok] $dev 可读可写"
    else
        echo "  [!] $dev 当前用户不可读写（$(ls -l "$dev" | awk '{print $1, $3, $4}')）"
    fi
done

step "3. 视频节点（by-id 别名）"
if ls -l /dev/v4l/by-id/ 2>/dev/null; then
    :
else
    echo "  (无 /dev/v4l/by-id/) —— 摄像头未插好，或系统没装 v4l-utils"
fi

step "4. 逐个试开 /dev/video*（判断哪个真能出图，并标出对应的 by-id 别名）"
CAM_SUGGEST=""
if [ -x "$PY" ]; then
    CAM_TMP=$(mktemp)
    "$PY" - <<'PYEOF' | tee "$CAM_TMP" | grep -v '^__CAMERA_WRIST__='
import glob
import os

try:
    import cv2
except Exception as exc:  # noqa: BLE001
    print(f"  (无法 import cv2: {exc})")
    raise SystemExit(0)

# /dev/v4l/by-id/xxx -> /dev/videoN 的映射（realpath 解析软链）
by_id = {}
for link in glob.glob("/dev/v4l/by-id/*"):
    try:
        by_id.setdefault(os.path.realpath(link), []).append(link)
    except OSError:
        pass

choice = ""
for path in sorted(glob.glob("/dev/video*")):
    cap = cv2.VideoCapture(path)
    ok = cap.isOpened()
    frame_ok = False
    if ok:
        ret, _ = cap.read()
        frame_ok = bool(ret)
    cap.release()
    tag = "可采集" if frame_ok else ("能打开但读不到帧" if ok else "打不开")
    aliases = by_id.get(os.path.realpath(path), [])
    alias_txt = f"   by-id: {', '.join(aliases)}" if aliases else "   (无 by-id 别名)"
    print(f"  {path}: {tag}{alias_txt}")
    if frame_ok and not choice:
        choice = aliases[0] if aliases else path

if choice:
    print(f"  能出图的节点: {choice}")
else:
    print("  (没有能出图的 video 节点)")
print(f"__CAMERA_WRIST__={choice}")
PYEOF
    CAM_SUGGEST=$(grep '^__CAMERA_WRIST__=' "$CAM_TMP" | head -n 1 | cut -d= -f2-)
    rm -f "$CAM_TMP"
else
    echo "  (未找到 $PY) —— 先跑 sh scripts/a1_bootstrap.sh"
fi

step "5. 建议写入 config/env 的值"
FIRST_TTY=$(printf '%s\n' "$TTYS" | head -n 1)
if [ -n "$FIRST_TTY" ]; then
    echo "  ROBOT_PORT=$FIRST_TTY        # 第 1 段检测到的实际串口"
else
    echo "  ROBOT_PORT=/dev/ttyACM0        # 未检测到串口设备；插好转接板后重跑本脚本"
fi
if [ -n "$CAM_SUGGEST" ]; then
    echo "  CAMERA_WRIST=$CAM_SUGGEST        # 第 4 段标「可采集」的那个节点对应的 by-id"
else
    echo "  CAMERA_WRIST=                    # 没找到能出图的摄像头：留空 = 不启用相机"
fi
echo
echo "  提示：优先用 /dev/v4l/by-id/ 下的别名，不要用 /dev/videoN ——"
echo "        板载 ISP/管理节点常占用 video0/video1（能打开却读不到帧），且重启后编号可能变。"
