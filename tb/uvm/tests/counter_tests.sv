// =============================================================================
// counter_tests.sv - UVM Test Suite for 8-bit Counter
// Tests run via Jenkins CI with +UVM_TESTNAME
// =============================================================================

package counter_test_pkg;
    import uvm_pkg::*;
    import counter_env_pkg::*;
    import counter_seq_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // Base Test
    // =========================================================================
    class counter_base_test extends uvm_test;
        `uvm_component_utils(counter_base_test)

        counter_env env;

        function new(string name = "counter_base_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = counter_env::type_id::create("env", this);
        endfunction

        function void end_of_elaboration_phase(uvm_phase phase);
            super.end_of_elaboration_phase(phase);
            uvm_top.print_topology();
        endfunction

        function void report_phase(uvm_phase phase);
            uvm_report_server svr;
            super.report_phase(phase);
            svr = uvm_report_server::get_server();
            if (svr.get_severity_count(UVM_FATAL) + svr.get_severity_count(UVM_ERROR) > 0)
                `uvm_info("TEST", "*** TEST FAILED ***", UVM_NONE)
            else
                `uvm_info("TEST", "*** TEST PASSED ***", UVM_NONE)
        endfunction
    endclass

    // =========================================================================
    // Test 1: Count Up — count 0→255→0 (full wrap)
    // =========================================================================
    class counter_count_up_test extends counter_base_test;
        `uvm_component_utils(counter_count_up_test)

        function new(string name = "counter_count_up_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            count_up_seq seq;
            phase.raise_objection(this);
            `uvm_info("TEST", "Starting Count Up Test (260 cycles, expect wrap at 255)", UVM_LOW)

            seq = count_up_seq::type_id::create("seq");
            seq.num_txns = 260;  // Past 255 to verify wrap
            seq.start(env.agent.sqr);

            #100;
            phase.drop_objection(this);
        endtask
    endclass

    // =========================================================================
    // Test 2: Count Down — load 0x0F, count down past zero
    // =========================================================================
    class counter_count_down_test extends counter_base_test;
        `uvm_component_utils(counter_count_down_test)

        function new(string name = "counter_count_down_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            load_and_count_seq seq;
            phase.raise_objection(this);
            `uvm_info("TEST", "Starting Count Down Test (load 0x0F, count down 24)", UVM_LOW)

            seq = load_and_count_seq::type_id::create("seq");
            seq.start_val = 8'h0F;
            seq.direction = 1;      // down
            seq.count_for = 24;     // Past zero to verify wrap
            seq.start(env.agent.sqr);

            #100;
            phase.drop_objection(this);
        endtask
    endclass

    // =========================================================================
    // Test 3: Parallel Load — verify multiple load operations
    // =========================================================================
    class counter_load_test extends counter_base_test;
        `uvm_component_utils(counter_load_test)

        function new(string name = "counter_load_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            load_and_count_seq seq;
            phase.raise_objection(this);
            `uvm_info("TEST", "Starting Load Test (3 load-count rounds)", UVM_LOW)

            // Round 1: Load 0xAA, count up 8
            seq = load_and_count_seq::type_id::create("seq1");
            seq.start_val = 8'hAA;
            seq.direction = 0;
            seq.count_for = 8;
            seq.start(env.agent.sqr);

            // Round 2: Load 0x55, count down 8
            seq = load_and_count_seq::type_id::create("seq2");
            seq.start_val = 8'h55;
            seq.direction = 1;
            seq.count_for = 8;
            seq.start(env.agent.sqr);

            // Round 3: Load 0x00, count up 4
            seq = load_and_count_seq::type_id::create("seq3");
            seq.start_val = 8'h00;
            seq.direction = 0;
            seq.count_for = 4;
            seq.start(env.agent.sqr);

            #100;
            phase.drop_objection(this);
        endtask
    endclass

    // =========================================================================
    // Test 4: Saturate Up — load 0xF8, count up in saturate mode
    // =========================================================================
    class counter_saturate_up_test extends counter_base_test;
        `uvm_component_utils(counter_saturate_up_test)

        function new(string name = "counter_saturate_up_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            saturate_seq seq;
            phase.raise_objection(this);
            `uvm_info("TEST", "Starting Saturate Up Test (load 0xF8, expect stick at 0xFF)", UVM_LOW)

            seq = saturate_seq::type_id::create("seq");
            seq.start_val = 8'hF8;
            seq.direction = 0;      // up
            seq.num_txns  = 20;     // Well past 0xFF
            seq.start(env.agent.sqr);

            #100;
            phase.drop_objection(this);
        endtask
    endclass

    // =========================================================================
    // Test 5: Saturate Down — load 0x05, count down in saturate mode
    // =========================================================================
    class counter_saturate_down_test extends counter_base_test;
        `uvm_component_utils(counter_saturate_down_test)

        function new(string name = "counter_saturate_down_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            saturate_seq seq;
            phase.raise_objection(this);
            `uvm_info("TEST", "Starting Saturate Down Test (load 0x05, expect stick at 0x00)", UVM_LOW)

            seq = saturate_seq::type_id::create("seq");
            seq.start_val = 8'h05;
            seq.direction = 1;      // down
            seq.num_txns  = 20;     // Well past 0x00
            seq.start(env.agent.sqr);

            #100;
            phase.drop_objection(this);
        endtask
    endclass

    // =========================================================================
    // Test 6: Enable Toggle — count should advance only on enabled cycles
    // =========================================================================
    class counter_enable_toggle_test extends counter_base_test;
        `uvm_component_utils(counter_enable_toggle_test)

        function new(string name = "counter_enable_toggle_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            enable_toggle_seq seq;
            phase.raise_objection(this);
            `uvm_info("TEST", "Starting Enable Toggle Test (64 cycles, en alternates)", UVM_LOW)

            seq = enable_toggle_seq::type_id::create("seq");
            seq.num_txns = 64;
            seq.start(env.agent.sqr);

            #100;
            phase.drop_objection(this);
        endtask
    endclass

    // =========================================================================
    // Test 7: Random Stress — fully constrained-random stimulus
    // =========================================================================
    class counter_random_test extends counter_base_test;
        `uvm_component_utils(counter_random_test)

        function new(string name = "counter_random_test", uvm_component parent = null);
            super.new(name, parent);
        endfunction

        task run_phase(uvm_phase phase);
            random_seq seq;
            phase.raise_objection(this);
            `uvm_info("TEST", "Starting Random Stress Test (512 transactions)", UVM_LOW)

            seq = random_seq::type_id::create("seq");
            seq.num_txns = 512;
            seq.start(env.agent.sqr);

            #200;
            phase.drop_objection(this);
        endtask
    endclass

endpackage
