// =============================================================================
// counter_8bit.sv - Parameterised 8-bit Counter
//
// Features:
//   - Synchronous reset (active-low)
//   - Count enable
//   - Up/down direction
//   - Parallel load
//   - Wrap or saturate mode
//   - Terminal count outputs (tc_max, tc_min)
// =============================================================================

module counter_8bit #(
    parameter int WIDTH = 8
)(
    input  logic              clk,
    input  logic              rst_n,
    input  logic              en,         // Count enable
    input  logic              dir,        // 0 = up, 1 = down
    input  logic              load,       // Parallel load (priority over count)
    input  logic [WIDTH-1:0]  load_val,   // Load value
    input  logic              saturate,   // 1 = saturate at limits, 0 = wrap
    output logic [WIDTH-1:0]  count,
    output logic              tc_max,     // Terminal count: at max value
    output logic              tc_min      // Terminal count: at min value
);

    localparam logic [WIDTH-1:0] MAX_VAL = {WIDTH{1'b1}};
    localparam logic [WIDTH-1:0] MIN_VAL = {WIDTH{1'b0}};

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= MIN_VAL;
        end else if (load) begin
            count <= load_val;
        end else if (en) begin
            if (!dir) begin
                // Count up
                if (count == MAX_VAL)
                    count <= saturate ? MAX_VAL : MIN_VAL;
                else
                    count <= count + 1'b1;
            end else begin
                // Count down
                if (count == MIN_VAL)
                    count <= saturate ? MIN_VAL : MAX_VAL;
                else
                    count <= count - 1'b1;
            end
        end
    end

    assign tc_max = (count == MAX_VAL);
    assign tc_min = (count == MIN_VAL);

endmodule
