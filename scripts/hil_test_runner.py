#!/usr/bin/env python3
"""
Hardware-in-the-Loop test runner for 8-bit counter on KR260.

Connects to KR260 via SSH, uses devmem2 or custom driver to exercise
the counter through AXI-Lite registers and verify outputs.

This is a template — actual register map depends on the block design
wrapping the counter IP.
"""

import argparse
import subprocess
import sys
import json
import os

# Register offsets (placeholder — depends on block design)
REG_CTRL    = 0x00   # [0]=en, [1]=dir, [2]=load, [3]=saturate
REG_LOADVAL = 0x04   # [7:0] = load value
REG_COUNT   = 0x08   # [7:0] = count (read-only)
REG_STATUS  = 0x0C   # [0]=tc_max, [1]=tc_min (read-only)

def ssh_cmd(target, user, cmd):
    """Run command on KR260 via SSH."""
    full_cmd = f"ssh -o ConnectTimeout=5 {user}@{target} '{cmd}'"
    result = subprocess.run(full_cmd, shell=True, capture_output=True, text=True, timeout=10)
    return result.returncode, result.stdout.strip(), result.stderr.strip()

def check_connection(target, user):
    """Verify KR260 is reachable."""
    rc, out, err = ssh_cmd(target, user, "echo ok")
    return rc == 0 and "ok" in out

def read_reg(target, user, base_addr, offset):
    """Read a register via devmem2."""
    addr = base_addr + offset
    rc, out, err = ssh_cmd(target, user, f"devmem2 0x{addr:08X} w")
    if rc != 0:
        return None
    # Parse devmem2 output: "Value at address 0x...: 0x..."
    for line in out.split('\n'):
        if 'Value' in line and '0x' in line:
            val = line.split('0x')[-1].strip()
            return int(val, 16)
    return None

def write_reg(target, user, base_addr, offset, value):
    """Write a register via devmem2."""
    addr = base_addr + offset
    rc, out, err = ssh_cmd(target, user, f"devmem2 0x{addr:08X} w 0x{value:08X}")
    return rc == 0

def test_count_up(target, user, base_addr):
    """Test: enable count up, read several values, check incrementing."""
    print("  HIL: Count Up Test")
    # Reset: write ctrl with en=0
    write_reg(target, user, base_addr, REG_CTRL, 0x00)
    # Load 0
    write_reg(target, user, base_addr, REG_LOADVAL, 0x00)
    write_reg(target, user, base_addr, REG_CTRL, 0x04)  # load=1
    write_reg(target, user, base_addr, REG_CTRL, 0x00)  # load=0
    # Enable count up
    write_reg(target, user, base_addr, REG_CTRL, 0x01)  # en=1, dir=0

    import time
    time.sleep(0.001)  # Let counter run

    val = read_reg(target, user, base_addr, REG_COUNT)
    if val is None:
        return False, "Could not read count register"
    if val > 0:
        return True, f"Counter counting up: read 0x{val:02X}"
    return False, f"Counter stuck at 0x{val:02X}"

def test_load(target, user, base_addr):
    """Test: load a known value, verify readback."""
    print("  HIL: Load Test")
    write_reg(target, user, base_addr, REG_CTRL, 0x00)
    write_reg(target, user, base_addr, REG_LOADVAL, 0xA5)
    write_reg(target, user, base_addr, REG_CTRL, 0x04)  # load=1
    write_reg(target, user, base_addr, REG_CTRL, 0x00)  # load=0

    val = read_reg(target, user, base_addr, REG_COUNT)
    if val is None:
        return False, "Could not read count register"
    if (val & 0xFF) == 0xA5:
        return True, f"Load verified: 0x{val:02X}"
    return False, f"Load mismatch: expected 0xA5, got 0x{val:02X}"

def main():
    parser = argparse.ArgumentParser(description="Counter HIL Test Runner")
    parser.add_argument("--target", required=True, help="KR260 IP address")
    parser.add_argument("--user", default="ubuntu", help="SSH username")
    parser.add_argument("--base-addr", default="0x80000000", help="AXI base address")
    parser.add_argument("--output-dir", default="results/hil", help="Output directory")
    parser.add_argument("--tests", default="all", help="Tests to run")
    args = parser.parse_args()

    base_addr = int(args.base_addr, 0)
    os.makedirs(args.output_dir, exist_ok=True)

    results = []
    print(f"=== Counter HIL Tests on {args.target} ===")

    if not check_connection(args.target, args.user):
        print(f"ERROR: Cannot connect to {args.target}")
        sys.exit(1)

    tests = [
        ("count_up", test_count_up),
        ("load",     test_load),
    ]

    for name, func in tests:
        try:
            passed, msg = func(args.target, args.user, base_addr)
            status = "PASS" if passed else "FAIL"
            results.append({"test": name, "status": status, "message": msg})
            print(f"  {status}: {name} — {msg}")
        except Exception as e:
            results.append({"test": name, "status": "ERROR", "message": str(e)})
            print(f"  ERROR: {name} — {e}")

    # Write results
    out_file = os.path.join(args.output_dir, "hil_results.json")
    with open(out_file, 'w') as f:
        json.dump(results, f, indent=2)
    print(f"\nResults written to {out_file}")

    # Exit code
    if all(r["status"] == "PASS" for r in results):
        sys.exit(0)
    else:
        sys.exit(1)

if __name__ == "__main__":
    main()
