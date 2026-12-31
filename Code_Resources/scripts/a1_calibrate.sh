#!/bin/sh
# 板卡端：follower 臂 + 底盘 校准（交互式，必须在终端里跑）。
# 用法： sh scripts/a1_calibrate.sh [--recalibrate]
set -eu

REPO_DIR=$(cd "$(dirname "$0")/.." && pwd)
. "$REPO_DIR/config/env"
LEROBOT_DIR=${LEROBOT_DIR:-$HOME/lerobot}
ROBOT_PORT=${ROBOT_PORT:-/dev/ttyACM0}
ROBOT_ID=${ROBOT_ID:-my_kiwi}
PY="$LEROBOT_DIR/.venv/bin/python"

[ -e "$ROBOT_PORT" ] || {
    printf '\033[31m[x]\033[0m 找不到 %s\n' "$ROBOT_PORT"
    printf '    先跑 sh scripts/a1_detect.sh 确认真实串口，并检查底盘供电\n'
    exit 1
}

cat <<'TIPS'
==========================================================
follower 校准（交互式，人在旁边；约 2 分钟）
==========================================================
机械臂有 6 个关节（ID1~6）+ 3 个轮子（ID7~9）：

  ID1  arm_shoulder_pan    底座旋转（左右转）
  ID2  arm_shoulder_lift   大臂抬起 / 放下
  ID3  arm_elbow_flex      小臂弯曲（伸直 ↔ 折起）
  ID4  arm_wrist_flex      腕部俯仰（上 ↔ 下）
  ID5  arm_wrist_roll      腕部自转 ── 整圈，不用摆
  ID6  arm_gripper         夹爪（张开 ↔ 夹紧）
  ID7  base_left_wheel   ┐
  ID8  base_back_wheel   ├ 3 个轮子 ── 整圈，不用摆
  ID9  base_right_wheel  ┘
----------------------------------------------------------
流程（两段，跟着屏幕提示按回车）：

  A. 摆「中间位姿」：6 个臂关节都摆到各自行程的正中间（夹爪半开）
     1 shoulder_pan 朝正前  2 shoulder_lift 竖直向上
     3 elbow_flex 小臂水平  4 wrist_flex 水平   5 wrist_roll 随便  6 gripper 半开
     → 然后按回车（这一步决定零点）

  B. 扫行程（下面 5 个关节，逐个慢慢从一端推到另一端，再推回来）：
     1 shoulder_pan    最左 ↔ 最右
     2 shoulder_lift   最低 ↔ 最高
     3 elbow_flex      完全伸直 ↔ 完全折起
     4 wrist_flex      往下扳到底 ↔ 往上扳到底
     6 gripper         完全张开 ↔ 完全夹紧
     → 全部扫完按回车
     （ID5 wrist_roll 和 ID7~9 轮子不用摆，程序自动给整圈 0..4095）

  C. 自动验证：读回校准文件 + 舵机寄存器比对，逐关节打印量程(°)
     全部关节正常才会显示「[ok] 校准有效」

注意：
  · 只推一个方向 → 会报 "Some motors have the same min and max values"，重来
  · 手按回车，别用脚本代按（残留换行会让记录立即结束）
  · 已有校准文件时会先问：回车=复用旧文件，输入 c 回车=重新校准（首次输 c）
==========================================================
TIPS
printf '\n准备好了按回车继续（Ctrl+C 放弃）... '
read -r _ || true

[ -x "$PY" ] || {
    printf '\033[31m[x]\033[0m 没找到 %s，先跑 sh scripts/a1_bootstrap.sh\n' "$PY"
    exit 1
}

# host 在跑会占用串口（connect 会报 ConnectionError）→ 先停掉
if pgrep -f 'a1_hos[t]\.py' >/dev/null 2>&1; then
    printf '\n\033[33m[!]\033[0m 检测到 host 正在运行（占用串口 %s）→ 先停掉它再校准\n' "$ROBOT_PORT"
    sh "$REPO_DIR/scripts/a1_host.sh" stop >/dev/null 2>&1 || true
    sleep 1
fi

cd "$LEROBOT_DIR"
"$PY" "$REPO_DIR/scripts/a1_calibrate.py" "$@"

CALIB="$HOME/.cache/huggingface/lerobot/calibration/robots/lekiwi/$ROBOT_ID.json"
printf '\n'
if [ -f "$CALIB" ]; then
    printf '\033[32m[ok]\033[0m 校准文件: %s\n' "$CALIB"
    printf '     下一步：到电脑端跑 scripts\\zero_align.ps1 做零点对齐\n'
else
    printf '\033[33m[!]\033[0m 没找到校准文件 %s，校准可能没保存成功\n' "$CALIB"
fi
