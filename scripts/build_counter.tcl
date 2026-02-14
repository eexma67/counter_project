# =============================================================================
# build_counter.tcl - Vivado Batch Synthesis for 8-bit Counter on KR260
#
# Usage: vivado -mode batch -source build_counter.tcl -tclargs <part> <rtl_dir> <xdc_dir> <width>
# =============================================================================

set part      [lindex $argv 0]
set rtl_dir   [lindex $argv 1]
set xdc_dir   [lindex $argv 2]
set width     [lindex $argv 3]

puts "=== Counter Synthesis ==="
puts "Part:  $part"
puts "RTL:   $rtl_dir"
puts "XDC:   $xdc_dir"
puts "Width: $width"

# Create in-memory project
create_project -in_memory -part $part

# Add RTL
read_verilog -sv ${rtl_dir}/counter_8bit.sv

# Set generic
set_property generic WIDTH=$width [current_fileset]

# Add constraints
read_xdc ${xdc_dir}/counter_kr260.xdc

# Synthesize (OOC mode for CI — no block design needed)
synth_design -top counter_8bit -part $part -mode out_of_context

# Reports
report_utilization -file utilization.rpt
report_timing_summary -file timing_summary.rpt

# Checkpoint
write_checkpoint -force counter_8bit_synth.dcp

puts "=== Synthesis Complete ==="
puts "Utilization:"
report_utilization
