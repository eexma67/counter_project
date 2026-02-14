// =============================================================================
// counter_env_pkg.sv - UVM Environment for 8-bit Counter Verification
// =============================================================================

package counter_env_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // Transaction
    // =========================================================================
    class counter_txn extends uvm_sequence_item;
        `uvm_object_utils(counter_txn)

        // Stimulus
        rand bit        en;
        rand bit        dir;        // 0=up, 1=down
        rand bit        load;
        rand bit [7:0]  load_val;
        rand bit        saturate;
        rand int unsigned delay;    // Inter-transaction gap (clocks)

        // Response (captured by monitor)
        logic [7:0] count;
        logic       tc_max;
        logic       tc_min;

        constraint c_delay   { delay inside {[0:3]}; }
        constraint c_no_load { load dist {0 := 90, 1 := 10}; }  // load is rare
        constraint c_dir     { dir  dist {0 := 70, 1 := 30}; }  // mostly up

        function new(string name = "counter_txn");
            super.new(name);
        endfunction

        function string convert2string();
            return $sformatf("en=%0b dir=%0b load=%0b load_val=0x%02h sat=%0b | cnt=0x%02h tc_max=%0b tc_min=%0b",
                             en, dir, load, load_val, saturate, count, tc_max, tc_min);
        endfunction
    endclass

    // =========================================================================
    // Driver
    // =========================================================================
    class counter_driver extends uvm_driver #(counter_txn);
        `uvm_component_utils(counter_driver)

        virtual counter_if vif;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual counter_if)::get(this, "", "vif", vif))
                `uvm_fatal("DRV", "Failed to get vif from config_db")
        endfunction

        task run_phase(uvm_phase phase);
            counter_txn txn;
            forever begin
                seq_item_port.get_next_item(txn);

                repeat (txn.delay) @(posedge vif.clk);

                @(posedge vif.clk);
                vif.drv_cb.en       <= txn.en;
                vif.drv_cb.dir      <= txn.dir;
                vif.drv_cb.load     <= txn.load;
                vif.drv_cb.load_val <= txn.load_val;
                vif.drv_cb.saturate <= txn.saturate;

                // Hold load for exactly 1 cycle
                if (txn.load) begin
                    @(posedge vif.clk);
                    vif.drv_cb.load <= 1'b0;
                end

                seq_item_port.item_done();
            end
        endtask
    endclass

    // =========================================================================
    // Monitor
    // =========================================================================
    class counter_monitor extends uvm_monitor;
        `uvm_component_utils(counter_monitor)

        virtual counter_if vif;
        uvm_analysis_port #(counter_txn) ap;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            ap = new("ap", this);
            if (!uvm_config_db#(virtual counter_if)::get(this, "", "vif", vif))
                `uvm_fatal("MON", "Failed to get vif from config_db")
        endfunction

        task run_phase(uvm_phase phase);
            counter_txn txn;
            // Wait for reset release
            @(posedge vif.rst_n);
            @(posedge vif.clk);

            forever begin
                @(posedge vif.clk);
                txn = counter_txn::type_id::create("mon_txn");
                txn.en       = vif.mon_cb.en;
                txn.dir      = vif.mon_cb.dir;
                txn.load     = vif.mon_cb.load;
                txn.load_val = vif.mon_cb.load_val;
                txn.saturate = vif.mon_cb.saturate;
                txn.count    = vif.mon_cb.count;
                txn.tc_max   = vif.mon_cb.tc_max;
                txn.tc_min   = vif.mon_cb.tc_min;
                ap.write(txn);
            end
        endtask
    endclass

    // =========================================================================
    // Scoreboard — behavioural reference model
    // =========================================================================
    class counter_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(counter_scoreboard)

        uvm_analysis_imp #(counter_txn, counter_scoreboard) imp;

        // Reference model state
        logic [7:0] ref_count;
        int match_count;
        int mismatch_count;
        int total_count;
        bit first_sample;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            imp = new("imp", this);
            ref_count      = 8'h00;
            match_count    = 0;
            mismatch_count = 0;
            total_count    = 0;
            first_sample   = 1;
        endfunction

        function void write(counter_txn txn);
            logic [7:0] expected;
            logic       exp_tc_max, exp_tc_min;

            total_count++;

            // Skip very first sample — inputs not yet applied
            if (first_sample) begin
                first_sample = 0;
                ref_count = txn.count;  // Sync to DUT initial state
                return;
            end

            // Reference model: compute expected next state from PREVIOUS inputs
            // (the monitor captures inputs and outputs on the same edge;
            //  the DUT output reflects the PREVIOUS cycle's inputs)
            // We predict in the write() of the PREVIOUS transaction.
            expected   = ref_count;
            exp_tc_max = (expected == 8'hFF);
            exp_tc_min = (expected == 8'h00);

            // Compare
            if (txn.count !== expected) begin
                `uvm_error("SCB", $sformatf("MISMATCH @ sample %0d: expected=0x%02h actual=0x%02h",
                           total_count, expected, txn.count))
                mismatch_count++;
            end else begin
                match_count++;
            end

            if (txn.tc_max !== exp_tc_max)
                `uvm_error("SCB", $sformatf("tc_max mismatch: expected=%0b actual=%0b (count=0x%02h)",
                           exp_tc_max, txn.tc_max, txn.count))
            if (txn.tc_min !== exp_tc_min)
                `uvm_error("SCB", $sformatf("tc_min mismatch: expected=%0b actual=%0b (count=0x%02h)",
                           exp_tc_min, txn.tc_min, txn.count))

            // Advance reference model for NEXT comparison using current inputs
            if (txn.load) begin
                ref_count = txn.load_val;
            end else if (txn.en) begin
                if (!txn.dir) begin
                    // Up
                    if (ref_count == 8'hFF)
                        ref_count = txn.saturate ? 8'hFF : 8'h00;
                    else
                        ref_count = ref_count + 1;
                end else begin
                    // Down
                    if (ref_count == 8'h00)
                        ref_count = txn.saturate ? 8'h00 : 8'hFF;
                    else
                        ref_count = ref_count - 1;
                end
            end
        endfunction

        function void report_phase(uvm_phase phase);
            super.report_phase(phase);
            `uvm_info("SCB", $sformatf("SCOREBOARD: Matches=%0d Mismatches=%0d Total=%0d",
                      match_count, mismatch_count, total_count), UVM_LOW)
            if (mismatch_count > 0)
                `uvm_error("SCB", "DATA INTEGRITY CHECK FAILED")
            else
                `uvm_info("SCB", "ALL CHECKS PASSED", UVM_LOW)
        endfunction
    endclass

    // =========================================================================
    // Agent
    // =========================================================================
    class counter_agent extends uvm_agent;
        `uvm_component_utils(counter_agent)

        counter_driver    drv;
        counter_monitor   mon;
        uvm_sequencer #(counter_txn) sqr;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            mon = counter_monitor::type_id::create("mon", this);
            if (is_active == UVM_ACTIVE) begin
                drv = counter_driver::type_id::create("drv", this);
                sqr = uvm_sequencer#(counter_txn)::type_id::create("sqr", this);
            end
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            if (is_active == UVM_ACTIVE)
                drv.seq_item_port.connect(sqr.seq_item_export);
        endfunction
    endclass

    // =========================================================================
    // Environment
    // =========================================================================
    class counter_env extends uvm_env;
        `uvm_component_utils(counter_env)

        counter_agent      agent;
        counter_scoreboard scb;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            agent = counter_agent::type_id::create("agent", this);
            scb   = counter_scoreboard::type_id::create("scb", this);
        endfunction

        function void connect_phase(uvm_phase phase);
            super.connect_phase(phase);
            agent.mon.ap.connect(scb.imp);
        endfunction
    endclass

endpackage
