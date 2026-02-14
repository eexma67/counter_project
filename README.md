# 8-bit Counter — Jenkins CI/CD + KR260 HIL Verification

Parameterised 8-bit counter with full UVM testbench, Jenkins CI pipeline, Vivado synthesis, and KR260 hardware-in-the-loop testing.

## Features (RTL)
- Synchronous active-low reset
- Count enable / direction (up/down)
- Parallel load
- Wrap or saturate mode
- Terminal count outputs (`tc_max`, `tc_min`)

## Project Structure
```
counter_project/
├── Jenkinsfile                         # CI/CD pipeline
├── rtl/
│   └── counter_8bit.sv                 # DUT
├── tb/uvm/
│   ├── counter_if.sv                   # Virtual interface
│   ├── tb_top.sv                       # Testbench top
│   ├── env/counter_env_pkg.sv          # Txn, driver, monitor, scoreboard, env
│   ├── sequences/counter_sequences.sv  # 6 sequence types
│   └── tests/counter_tests.sv          # 7 UVM tests
├── constraints/
│   └── counter_kr260.xdc              # Timing constraints
└── scripts/
    ├── build_counter.tcl               # Vivado synthesis
    ├── uvm_log_to_junit.py            # Log → JUnit XML
    └── hil_test_runner.py             # KR260 HIL tests
```

## UVM Tests
| # | Test                          | Checks                              |
|---|-------------------------------|-------------------------------------|
| 1 | counter_count_up_test         | Count 0→255→0 wrap                  |
| 2 | counter_count_down_test       | Load 0x0F, count down past zero     |
| 3 | counter_load_test             | 3 load-count rounds, both dirs      |
| 4 | counter_saturate_up_test      | Load 0xF8, verify stick at 0xFF     |
| 5 | counter_saturate_down_test    | Load 0x05, verify stick at 0x00     |
| 6 | counter_enable_toggle_test    | Alternating enable, verify gating   |
| 7 | counter_random_test           | 512 constrained-random transactions |

## Quick Run (local xsim)
```bash
source /opt/Xilinx/Vivado/2024.1/settings64.sh
mkdir -p sim && cd sim
xvlog -sv -d WIDTH=8 -L uvm ../rtl/counter_8bit.sv ../tb/uvm/counter_if.sv \
    ../tb/uvm/env/counter_env_pkg.sv ../tb/uvm/sequences/counter_sequences.sv \
    ../tb/uvm/tests/counter_tests.sv ../tb/uvm/tb_top.sv
xelab tb_top -relax -s sim_snapshot -L uvm -timescale 1ns/1ps
xsim sim_snapshot -testplusarg "UVM_TESTNAME=counter_count_up_test" \
    -testplusarg "UVM_VERBOSITY=UVM_MEDIUM" -runall
```

## Jenkins Setup
1. Create a new Pipeline job in Jenkins
2. Point SCM to this repository
3. Build parameters: `WIDTH` (default 8), `BUILD_TYPE`, `RUN_HIL`, `KR260_TARGET`
4. Requires: Vivado 2024.1, verilator (for lint), Python 3

## KR260 HIL
Requires a block design wrapping `counter_8bit` with AXI-Lite register access.
The `hil_test_runner.py` connects via SSH and uses `devmem2` to exercise the counter.
