## =============================================================================
## counter_kr260.xdc - Timing Constraints for 8-bit Counter on KR260
##
## The KR260 uses PS-generated clocks routed to PL via EMIO.
## For standalone OOC synthesis, we define a virtual clock.
## =============================================================================

## 100 MHz clock (PS → PL or external)
create_clock -period 10.000 -name sys_clk [get_ports clk]

## Input delay constraints (assume 2ns setup relative to clk)
set_input_delay -clock sys_clk -max 2.0 [get_ports {en dir load saturate}]
set_input_delay -clock sys_clk -min 0.5 [get_ports {en dir load saturate}]
set_input_delay -clock sys_clk -max 2.0 [get_ports {load_val[*]}]
set_input_delay -clock sys_clk -min 0.5 [get_ports {load_val[*]}]

## Output delay constraints
set_output_delay -clock sys_clk -max 2.0 [get_ports {count[*] tc_max tc_min}]
set_output_delay -clock sys_clk -min 0.5 [get_ports {count[*] tc_max tc_min}]

## Reset is asynchronous — false path for timing
set_false_path -from [get_ports rst_n]
