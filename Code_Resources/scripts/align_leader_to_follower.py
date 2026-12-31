"""零点对齐：把 leader 各关节零点对齐到 follower（两边需处于同一物理姿势）。

原理
    DEGREES 模式下 leader 角度 = (raw - mid) * 360/4095，
    改写舵机 homing_offset 就能让 raw 平移，从而让角度平移。
    脚本会实测校验符号（old-delta / old+delta 取误差更小的那个），不靠猜。

前置
    1) follower 松扭矩，并把 leader 与 follower 摆成**完全一样**的姿势
       （底座朝前、大臂竖直、小臂水平、腕部水平、夹爪半开）
    2) 板端 host 已启动（torque 已使能，会保持该姿势）

用法
    python scripts/align_leader_to_follower.py --dry-run   # 只测差，不写入
    python scripts/align_leader_to_follower.py             # 测差 + 对齐 + 复测

一般通过 scripts/zero_align.ps1 调用（它会自动完成"停 host → 松扭矩 → 摆姿势 → 起 host"）。
"""

from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from _env import cfg  # noqa: E402

from lerobot.robots.lekiwi import LeKiwiClient, LeKiwiClientConfig  # noqa: E402
from lerobot.teleoperators.so_leader import SO100Leader, SO100LeaderConfig  # noqa: E402

JOINTS = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]
K = 360.0 / 4095.0
SAMPLES = 6
TOLERANCE_DEG = 1.0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="leader 零点对齐到 follower")
    ap.add_argument("-n", "--dry-run", action="store_true", help="只测差，不写入校准文件")
    args = ap.parse_args(argv)

    robot_cfg = LeKiwiClientConfig(
        remote_ip=cfg("BOARD_IP"),
        id=cfg("CLIENT_ID", "my_lekiwi"),
        port_zmq_cmd=int(cfg("ZMQ_CMD_PORT", "5555")),
        port_zmq_observations=int(cfg("ZMQ_OBS_PORT", "5556")),
    )
    leader_cfg = SO100LeaderConfig(
        port=cfg("LEADER_PORT", "COM11"),
        id=cfg("LEADER_ID", "my_awesome_leader_arm"),
    )

    print(f"连接 host: tcp://{robot_cfg.remote_ip}:{robot_cfg.port_zmq_cmd}")
    robot = LeKiwiClient(robot_cfg)
    robot.connect()
    f_acc = dict.fromkeys(JOINTS, 0.0)
    for _ in range(SAMPLES):
        obs = robot.get_observation()
        for j in JOINTS:
            f_acc[j] += obs[f"arm_{j}.pos"]
        time.sleep(0.05)
    robot.disconnect()
    f_val = {j: f_acc[j] / SAMPLES for j in JOINTS}

    leader = SO100Leader(SO100LeaderConfig(port=leader_cfg.port, id=leader_cfg.id))
    leader.connect(calibrate=False)
    bus = leader.bus
    l_val = {j: leader.get_action()[f"{j}.pos"] for j in JOINTS}

    print(f"\n{'joint':<15}{'leader':>10}{'follower':>10}{'delta':>10}{'delta_raw':>11}")
    print("-" * 56)
    plan = {}
    for j in JOINTS:
        delta_deg = f_val[j] - l_val[j]
        delta_raw = round(delta_deg / K)
        old = leader.calibration[j].homing_offset
        plan[j] = {"old": old, "delta_raw": delta_raw}
        print(f"{j:<15}{l_val[j]:>10.2f}{f_val[j]:>10.2f}{delta_deg:>10.2f}{delta_raw:>11}")

    worst = max(abs(f_val[j] - l_val[j]) for j in JOINTS)
    if args.dry_run:
        bus.disconnect()
        print(f"\n[dry-run] 最大偏差 {worst:.2f}°，未写入。去掉 --dry-run 即执行对齐。")
        return 0

    MAX_OFFSET = 2047  # Feetech Homing_Offset 为 11 位符号-幅值：[-2047, 2047]

    def candidates(sign: int) -> dict[str, int]:
        return {j: plan[j]["old"] - sign * plan[j]["delta_raw"] for j in JOINTS}

    # ---- 写入前检查，避免写一半炸掉（会留下半对齐状态） ----
    big = {j: f_val[j] - l_val[j] for j in JOINTS if abs(f_val[j] - l_val[j]) > 20.0}
    if big:
        print("\n[x] 以下关节偏差 > 20°，不像零点偏差 —— 多半是两侧「校准的中间位姿」不一致，或姿势没摆成一样：")
        for j, d in big.items():
            print(f"    - {j}: delta {d:+.2f}°（leader {l_val[j]:.2f}° / follower {f_val[j]:.2f}°）")
        print("    处理：")
        print("      ① 确认两侧校准时「中间位姿」摆对（wrist_flex 水平、shoulder_lift 竖直向上…）")
        print("      ② 重校对应侧：板端 sh scripts/a1_calibrate.sh --recalibrate")
        print("                   电脑端 powershell -ExecutionPolicy Bypass -File scripts\\win_calibrate.ps1")
        print("      ③ 两臂重摆成完全一样的姿势，再跑 zero_align.ps1")
        bus.disconnect()
        return 1

    valid_signs = [s for s in (1, -1) if all(abs(v) <= MAX_OFFSET for v in candidates(s).values())]
    if not valid_signs:
        print(f"\n[x] 对齐后的 Homing_Offset 会超出舵机范围 ±{MAX_OFFSET}，无法写入：{candidates(1)}")
        print("    这是校准本身的问题（homing 已接近极限）→ 请按上面 ② 重校后再对齐")
        bus.disconnect()
        return 1

    def apply(sign: int) -> float:
        cand = candidates(sign)
        try:
            for j in JOINTS:
                bus.write("Homing_Offset", j, cand[j])
        except Exception as exc:  # noqa: BLE001
            # 写到一半失败 → 恢复原值，避免留下半对齐状态
            for j in JOINTS:
                try:
                    bus.write("Homing_Offset", j, plan[j]["old"])
                except Exception:  # noqa: BLE001
                    pass
            raise RuntimeError(f"写入 Homing_Offset 失败（已恢复原值）: {exc}") from exc
        time.sleep(0.3)
        return sum(abs(f_val[j] - leader.get_action()[f"{j}.pos"]) for j in JOINTS)

    errs: dict[int, float] = {}
    try:
        for s in valid_signs:
            errs[s] = apply(s)
        use_sign = min(errs, key=errs.get)
        apply(use_sign)
    except RuntimeError as exc:
        print(f"\n[x] {exc}")
        bus.disconnect()
        return 1
    detail = "，".join(
        f"{'old-delta' if s == 1 else 'old+delta'}={errs[s]:.2f}" for s in valid_signs
    )
    print(f"\n符号校验：{detail} → 采用 {'old-delta' if use_sign == 1 else 'old+delta'}")

    l_new = leader.get_action()
    print(f"\n{'joint':<15}{'leader(新)':>12}{'follower':>10}{'残差':>9}")
    print("-" * 46)
    residual_max = 0.0
    for j in JOINTS:
        cal = leader.calibration[j]
        leader.calibration[j] = type(cal)(
            id=cal.id,
            drive_mode=cal.drive_mode,
            homing_offset=int(plan[j]["old"] - use_sign * plan[j]["delta_raw"]),
            range_min=cal.range_min,
            range_max=cal.range_max,
        )
        residual = f_val[j] - l_new[f"{j}.pos"]
        residual_max = max(residual_max, abs(residual))
        print(f"{j:<15}{l_new[f'{j}.pos']:>12.2f}{f_val[j]:>10.2f}{residual:>9.2f}")

    bus.write_calibration(leader.calibration)
    leader._save_calibration()
    bus.disconnect()
    print(f"\n已保存: {leader.calibration_fpath}")

    if residual_max > TOLERANCE_DEG:
        print(f"[!] 最大残差 {residual_max:.2f}° 超过 {TOLERANCE_DEG}°，建议重摆姿势再跑一次")
        return 1
    print(f"[ok] 最大残差 {residual_max:.2f}° ≤ {TOLERANCE_DEG}°")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
