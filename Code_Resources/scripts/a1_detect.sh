#!/bin/sh
# 板卡端设备探测：舵机总线串口 + 摄像头节点，并给出可直接粘贴到 config/env 的建议值。
# 用法： sh scripts/a1_detect.sh
set -u

REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$REPO_DIR/config/env" ] && . "$REPO_DIR/config/env"
LEROBOT_DIR=${LEROBOT_DIR:-$HOME/lerobot}
PY="$LEROBOT_DIR/.venv/bin/python"

step() { printf '\n\033[36m== %s ==\033[0m\n' "$1"; }

# 把 config/env 里的 KEY 回填为 VALUE（只改那一行，保留注释和其它行）
set_env_value() {
    _f="$REPO_DIR/config/env"; _k="$1"; _v="$2"
    if ! grep -q "^${_k}=" "$_f"; then
        printf '%s=%s\n' "$_k" "$_v" >> "$_f"
        echo "  [ok] 已回填 config/env: ${_k}=${_v}（新增）"
        return 0
    fi
    _cur=$(grep "^${_k}=" "$_f" | head -n 1 | cut -d= -f2-)
    if [ "$_cur" = "$_v" ]; then
        echo "  [=] ${_k} 已是 ${_v}，无需修改"
        return 0
    fi
    _tmp="${_f}.tmp.$$"
    awk -v k="$_k" -v v="$_v" 'BEGIN{FS=OFS="="} $1==k {print k "=" v; next} {print}' "$_f" > "$_tmp" && mv "$_tmp" "$_f"
    echo "  [ok] 已回填 config/env: ${_k}=${_v}（原 ${_cur}）"
}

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

step "6. 回填 config/env"
ENV_FILE="$REPO_DIR/config/env"
if [ ! -f "$ENV_FILE" ]; then
    echo "  (没有 $ENV_FILE) —— 先跑 sh scripts/a1_bootstrap.sh 生成 config/env"
else
    TTY_COUNT=$(printf '%s\n' "$TTYS" | grep -c . || true)
    if [ "$TTY_COUNT" -eq 1 ] && [ -n "$FIRST_TTY" ]; then
        set_env_value ROBOT_PORT "$FIRST_TTY"
    elif [ "$TTY_COUNT" -gt 1 ]; then
        echo "  [!] 检测到多个串口，无法自动确定 ROBOT_PORT —— 请按第 1 段手动改 config/env"
    else
        echo "  [!] 没检测到串口设备，ROBOT_PORT 不动"
    fi

    if [ -n "$CAM_SUGGEST" ]; then
        set_env_value CAMERA_WRIST "$CAM_SUGGEST"
    else
        _cur_cam=$(grep '^CAMERA_WRIST=' "$ENV_FILE" | head -n 1 | cut -d= -f2-)
        case "$_cur_cam" in
            *EXAMPLE*)
                set_env_value CAMERA_WRIST ""
                echo "  [!] 没检测到能出图的摄像头：已清掉占位符 CAMERA_WRIST（留空 = 不启用相机）"
                ;;
            "")
                echo "  [=] 没检测到能出图的摄像头：CAMERA_WRIST 已是空（= 不启用相机）"
                ;;
            *)
                echo "  [!] 没检测到能出图的摄像头：保留现有 CAMERA_WRIST=$_cur_cam（若已拔掉可手动置空）"
                ;;
        esac
    fi
    echo
    echo "  下一步：sh scripts/a1_calibrate.sh（首次校准 follower）→ sh scripts/a1_host.sh start"
fi

step "7. 检查结论"
READY=1
if [ -z "$FIRST_TTY" ]; then
    echo "  [x] 舵机总线串口：未识别"
    echo "      → 请检查：① 舵机转接板 USB 是否插好  ② 底盘电池是否上电  ③ lsusb 是否能看到 1a86:55d3"
    READY=0
else
    echo "  [ok] 舵机总线串口：$FIRST_TTY"
fi
if id -nG 2>/dev/null | tr ' ' '\n' | grep -qx dialout; then
    echo "  [ok] 串口权限：当前用户 $(id -un) 在 dialout 组"
else
    echo "  [x] 串口权限：当前用户 $(id -un) 不在 dialout 组"
    echo "      → 执行 sudo usermod -aG dialout $(id -un) ，然后重新登录 SSH（或 newgrp dialout）"
    READY=0
fi
if [ -n "$CAM_SUGGEST" ]; then
    echo "  [ok] 腕部相机：$CAM_SUGGEST"
else
    echo "  [i] 腕部相机：未识别（不阻塞；CAMERA_WRIST 留空 = 不启用相机）"
fi
echo
if [ "$READY" -eq 1 ]; then
    echo "  [ok] 环境就绪：检测到的设备已写入 config/env；下一步 sh scripts/a1_calibrate.sh → sh scripts/a1_host.sh start"
else
    echo "  [x] 环境未就绪：请先按上面 [x] 项检查接入/权限，修好后重跑 sh scripts/a1_detect.sh"
    exit 1
fi
