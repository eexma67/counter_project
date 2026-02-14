// =============================================================================
// tb_top.sv - UVM Testbench Top Module for 8-bit Counter
// =============================================================================

`timescale 1ns/1ps

`include "uvm_macros.svh"
import uvm_pkg::*;
import counter_env_pkg::*;
import counter_seq_pkg::*;
import counter_test_pkg::*;

module tb_top;

    // =========================================================================
    // Parameters
    // =========================================================================
    parameter int WIDTH = `WIDTH;

    // =========================================================================
    // Clock and Reset
    // =========================================================================
    logic clk   = 0;
    logic rst_n = 0;

    always #5 clk = ~clk;  // 100 MHz

    initial begin
        rst_n = 0;
        #50;
        @(posedge clk) rst_n = 1;
    end

    // =========================================================================
    // DUT Signals
    // =========================================================================
    logic              en;
    logic              dir;
    logic              load;
    logic [WIDTH-1:0]  load_val;
    logic              saturate;
    logic [WIDTH-1:0]  count;
    logic              tc_max;
    logic              tc_min;

    // =========================================================================
    // DUT
    // =========================================================================
    counter_8bit #(
        .WIDTH (WIDTH)
    ) dut (
        .clk      (clk),
        .rst_n    (rst_n),
        .en       (en),
        .dir      (dir),
        .load     (load),
        .load_val (load_val),
        .saturate (saturate),
        .count    (count),
        .tc_max   (tc_max),
        .tc_min   (tc_min)
    );

    // =========================================================================
    // Virtual Interface
    // =========================================================================
    counter_if #(.WIDTH(WIDTH)) vif (clk, rst_n);

    // Connect VIF outputs → DUT inputs
    assign en       = vif.en;
    assign dir      = vif.dir;
    assign load     = vif.load;
    assign load_val = vif.load_val;
    assign saturate = vif.saturate;

    // Connect DUT outputs → VIF inputs
    assign vif.count  = count;
    assign vif.tc_max = tc_max;
    assign vif.tc_min = tc_min;

    // =========================================================================
    // UVM Config & Run
    // =========================================================================
    initial begin
        uvm_config_db#(virtual counter_if)::set(null, "*", "vif", vif);
        uvm_config_db#(int)::set(null, "*", "WIDTH", WIDTH);
        run_test();
    end

    // =========================================================================
    // Timeout Watchdog
    // =========================================================================
    initial begin
        #1_000_000; // 1ms — plenty for a counter test
        `uvm_fatal("TB_TOP", "Simulation timeout!")
    end

    // =========================================================================
    // Waveform Dump
    // =========================================================================
    initial begin
        if ($test$plusargs("DUMP_WAVES")) begin
            $dumpfile("waves.vcd");
            $dumpvars(0, tb_top);
        end
    end

endmodule
