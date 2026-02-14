// =============================================================================
// counter_if.sv - UVM Virtual Interface for 8-bit Counter
// =============================================================================

`timescale 1ns/1ps

interface counter_if #(
    parameter int WIDTH = 8
)(
    input logic clk,
    input logic rst_n
);

    logic              en;
    logic              dir;
    logic              load;
    logic [WIDTH-1:0]  load_val;
    logic              saturate;
    logic [WIDTH-1:0]  count;
    logic              tc_max;
    logic              tc_min;

    clocking drv_cb @(posedge clk);
        default input #1 output #1;
        output  en;
        output  dir;
        output  load;
        output  load_val;
        output  saturate;
        input   count;
        input   tc_max;
        input   tc_min;
    endclocking

    clocking mon_cb @(posedge clk);
        default input #1;
        input   en;
        input   dir;
        input   load;
        input   load_val;
        input   saturate;
        input   count;
        input   tc_max;
        input   tc_min;
    endclocking

    modport driver  (clocking drv_cb, input rst_n);
    modport monitor (clocking mon_cb, input rst_n);

endinterface
