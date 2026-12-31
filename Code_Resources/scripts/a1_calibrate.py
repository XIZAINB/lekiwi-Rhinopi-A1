"""[板卡端] follower 校准（交互式，必须在终端里跑）。

相比上游 `lerobot-calibrate` 的改进：
  1. cameras={}：不连接相机 —— 上游默认配置会连 /dev/video0、/dev/video2，
     在 A1 上这两个常是 ISP 管理节点，打不开就直接报错，导致校准根本进不去。
  2. 不依赖 uv 的入口脚本（部分环境 `uv run lerobot-calibrate` 会 Failed to spawn）。
  3. 上游英文提示换成中文分步提示（逐关节说明怎么摆）。
  4. 校准后自动验证：逐关节量程 + 与舵机寄存器回读比对，通过才报「校准有效」。

用法：
  sh scripts/a1_calibrate.sh                # 已校准且匹配 → 直接退出
  sh scripts/a1_calibrate.sh --recalibrate  # 强制重新校准
"""

from __future__ import annotations

import builtins
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _env import cfg  # noqa: E402

from lerobot.robots.lekiwi import LeKiwi, LeKiwiConfig  # noqa: E402

# 整圈关节：量程固定 0..4095，不需要扫行程
FULL_TURN = ("arm_wrist_roll", "base_left_wheel", "base_back_wheel", "base_right_wheel")
# 非整圈关节的量程门槛（raw 步，4096 步 = 360°，100 步 ≈ 8.8°）
MIN_SPAN_RAW = 100
WARN_SPAN_RAW = 300

_orig_input = builtins.input


def _guide_input(prompt: str = "") -> str:
    """把上游 lerobot 的英文 input() 提示换成中文分步提示。"""
    p = prompt or ""
    if "Press ENTER to use provided calibration file" in p:
        print()
        print("== 发现已有的校准文件 ==")
        print("  · 直接按回车 = 复用这份旧校准（不重新摆臂）")
        print("  · 输入 c 再回车 = 重新校准（首次装配 / 换过舵机 / 想重来，选这个）")
        return _orig_input("请选择 [回车=复用 / c=重校] > ")
    if "middle of its range of motion" in p:
        print()
        print("== 阶段 A：摆「中间位姿」（决定零点） ==")
        print("  把 6 个臂关节都摆到各自行程的正中间（夹爪半开）：")
        print("   1 shoulder_pan   朝正前方")
        print("   2 shoulder_lift  大臂竖直向上")
        print("   3 elbow_flex     小臂水平向前")
        print("   4 wrist_flex     腕部水平")
        print("   5 wrist_roll     任意（整圈，不用摆）")
        print("   6 gripper        半开")
        return _orig_input("摆好后按回车（锁定零点）... ")
    if "entire ranges of motion" in p:
        print()
        print("== 阶段 B：扫行程（逐个关节慢慢推完一整个来回） ==")
        print("  下面 5 个关节每个都要：从一端慢慢推到另一端，再推回来：")
        print("   1 shoulder_pan   最左 ↔ 最右")
        print("   2 shoulder_lift  最低 ↔ 最高")
        print("   3 elbow_flex     完全伸直 ↔ 完全折起")
        print("   4 wrist_flex     往下扳到底 ↔ 往上扳到底")
        print("   6 gripper        完全张开 ↔ 完全夹紧")
        print("  （5 wrist_roll 和 3 个轮子不用摆，程序自动给整圈 0..4095）")
        return _orig_input("全部扫完后按回车结束记录... ")
    return _orig_input(prompt)


def verify_calibration(robot) -> list[str]:
    """校准后自检：逐关节打印量程 + 回读舵机寄存器比对。返回问题列表（空 = 有效）。"""
    problems: list[str] = []
    cal = robot.calibration or {}
    motors = robot.bus.motors

    print()
    print("== 校准验证 ==")
    print(f"  {'关节':<20} {'ID':<3} {'量程(raw)':<12} {'量程(°)':>8}  {'回零偏移':>8}  结果")
    for name, motor in motors.items():
        c = cal.get(name)
        if c is None:
            problems.append(f"{name}: 校准里缺这个关节")
            print(f"  {name:<20} {motor.id:<3} {'-':<12} {'-':>8}  {'-':>8}  缺失")
            continue
        if c.id != motor.id:
            problems.append(f"{name}: 校准 id={c.id} 与舵机 id={motor.id} 不一致")
        span = int(c.range_max) - int(c.range_min)
        deg = span * 360.0 / 4096.0
        verdict = "OK"
        if name in FULL_TURN:
            if int(c.range_min) != 0 or int(c.range_max) != 4095:
                verdict = "整圈异常"
                problems.append(f"{name}: 整圈关节应为 0..4095，实际 {c.range_min}..{c.range_max}")
        else:
            if span <= 0:
                verdict = "无效"
                problems.append(f"{name}: 量程 {c.range_min}..{c.range_max}（没扫到行程）")
            elif span < MIN_SPAN_RAW:
                verdict = "偏小!"
                problems.append(f"{name}: 量程只有 {deg:.1f}°，疑似没推到两端限位")
            elif span < WARN_SPAN_RAW:
                verdict = "偏小"
        print(
            f"  {name:<20} {c.id:<3} {c.range_min:>5}..{c.range_max:<5} {deg:>8.1f}°  "
            f"{c.homing_offset:>8}  {verdict}"
        )

    # 1) 校准文件确实落盘、关节齐全
    try:
        on_disk = json.loads(Path(robot.calibration_fpath).read_text())
        missing = [n for n in motors if n not in on_disk]
        if missing:
            problems.append(f"校准文件缺关节: {missing}")
    except Exception as exc:  # noqa: BLE001
        problems.append(f"读取校准文件失败: {exc}")

    # 2) 舵机寄存器里的值与文件一致（即 robot.bus.is_calibrated）
    try:
        same = bool(robot.bus.is_calibrated)
    except Exception as exc:  # noqa: BLE001
        same = False
        problems.append(f"回读舵机校准寄存器失败: {exc}")
    print(f"  舵机寄存器回读比对：{'一致（校准已写入舵机）' if same else '不一致（写入失败？）'}")
    if not same:
        problems.append("舵机寄存器里的校准与文件不一致")
    return problems


def main() -> int:
    force = "--recalibrate" in sys.argv

    robot_cfg = LeKiwiConfig(
        id=cfg("ROBOT_ID", "my_kiwi"),
        port=cfg("ROBOT_PORT", "/dev/ttyACM0"),
        cameras={},
    )
    robot = LeKiwi(robot_cfg)
    print(f"机器人: id={robot_cfg.id} port={robot_cfg.port}")
    print(f"校准文件: {robot.calibration_fpath}")

    try:
        robot.bus.connect()
    except (ConnectionError, OSError) as exc:
        print()
        print(f"[x] 连不上舵机总线 {robot_cfg.port}: {exc}")
        print("    请检查：")
        print("      ① host 是否在运行占着串口 → sh scripts/a1_host.sh stop")
        print("      ② 底盘电池是否上电（舵机没电不会回包）")
        print("      ③ 串口对不对 → sh scripts/a1_detect.sh")
        return 1

    try:
        if force or not robot.is_calibrated:
            builtins.input = _guide_input
            try:
                robot.calibrate()  # 内部会 input()，提示已换成中文分步提示
            finally:
                builtins.input = _orig_input
        else:
            print("已校准且与舵机一致，无需重校（要强制重校加 --recalibrate）")
        robot.configure()

        if not robot.calibration_fpath.is_file():
            print("! 没有生成校准文件，请检查上面的输出")
            return 1
        problems = verify_calibration(robot)  # 必须在 disconnect 前做（要回读舵机寄存器）
        ok = not problems
    except KeyboardInterrupt:
        print("\n已中断，未保存")
        return 130
    finally:
        try:
            robot.disconnect()
        except Exception:  # noqa: BLE001
            pass

    print()
    if not ok:
        print(f"[x] 校准存在 {len(problems)} 个疑点，不能确认有效：")
        for p in problems:
            print(f"    - {p}")
        print("    → 检查机械臂后重跑： sh scripts/a1_calibrate.sh --recalibrate")
        return 1

    print(f"[ok] 校准有效：{len(robot.bus.motors)} 个关节量程正常，校准文件与舵机寄存器一致")
    print(f"     校准文件：{robot.calibration_fpath}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
