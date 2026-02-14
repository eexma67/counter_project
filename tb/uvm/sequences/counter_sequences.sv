// =============================================================================
// counter_sequences.sv - UVM Sequences for 8-bit Counter
// =============================================================================

package counter_seq_pkg;
    import uvm_pkg::*;
    import counter_env_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // Count Up Sequence — enable counting up for N cycles
    // =========================================================================
    class count_up_seq extends uvm_sequence #(counter_txn);
        `uvm_object_utils(count_up_seq)

        int unsigned num_txns = 64;

        function new(string name = "count_up_seq");
            super.new(name);
        endfunction

        task body();
            counter_txn txn;
            for (int i = 0; i < num_txns; i++) begin
                txn = counter_txn::type_id::create($sformatf("up_%0d", i));
                start_item(txn);
                txn.en       = 1;
                txn.dir      = 0;  // up
                txn.load     = 0;
                txn.load_val = 0;
                txn.saturate = 0;
                txn.delay    = 0;
                finish_item(txn);
            end
        endtask
    endclass

    // =========================================================================
    // Count Down Sequence — enable counting down for N cycles
    // =========================================================================
    class count_down_seq extends uvm_sequence #(counter_txn);
        `uvm_object_utils(count_down_seq)

        int unsigned num_txns = 64;

        function new(string name = "count_down_seq");
            super.new(name);
        endfunction

        task body();
            counter_txn txn;
            for (int i = 0; i < num_txns; i++) begin
                txn = counter_txn::type_id::create($sformatf("dn_%0d", i));
                start_item(txn);
                txn.en       = 1;
                txn.dir      = 1;  // down
                txn.load     = 0;
                txn.load_val = 0;
                txn.saturate = 0;
                txn.delay    = 0;
                finish_item(txn);
            end
        endtask
    endclass

    // =========================================================================
    // Load and Count Sequence — load a value then count from it
    // =========================================================================
    class load_and_count_seq extends uvm_sequence #(counter_txn);
        `uvm_object_utils(load_and_count_seq)

        bit [7:0]    start_val  = 8'hF0;
        bit          direction  = 0;      // 0=up
        int unsigned count_for  = 32;

        function new(string name = "load_and_count_seq");
            super.new(name);
        endfunction

        task body();
            counter_txn txn;

            // Load
            txn = counter_txn::type_id::create("load_txn");
            start_item(txn);
            txn.en       = 0;
            txn.dir      = direction;
            txn.load     = 1;
            txn.load_val = start_val;
            txn.saturate = 0;
            txn.delay    = 0;
            finish_item(txn);

            // Count
            for (int i = 0; i < count_for; i++) begin
                txn = counter_txn::type_id::create($sformatf("cnt_%0d", i));
                start_item(txn);
                txn.en       = 1;
                txn.dir      = direction;
                txn.load     = 0;
                txn.load_val = 0;
                txn.saturate = 0;
                txn.delay    = 0;
                finish_item(txn);
            end
        endtask
    endclass

    // =========================================================================
    // Saturate Sequence — count to boundary and check saturation
    // =========================================================================
    class saturate_seq extends uvm_sequence #(counter_txn);
        `uvm_object_utils(saturate_seq)

        int unsigned num_txns = 20;
        bit          direction = 0;
        bit [7:0]    start_val = 8'hF0;

        function new(string name = "saturate_seq");
            super.new(name);
        endfunction

        task body();
            counter_txn txn;

            // Load near boundary
            txn = counter_txn::type_id::create("load_txn");
            start_item(txn);
            txn.en       = 0;
            txn.dir      = direction;
            txn.load     = 1;
            txn.load_val = start_val;
            txn.saturate = 1;
            txn.delay    = 0;
            finish_item(txn);

            // Count in saturate mode — should stick at boundary
            for (int i = 0; i < num_txns; i++) begin
                txn = counter_txn::type_id::create($sformatf("sat_%0d", i));
                start_item(txn);
                txn.en       = 1;
                txn.dir      = direction;
                txn.load     = 0;
                txn.load_val = 0;
                txn.saturate = 1;
                txn.delay    = 0;
                finish_item(txn);
            end
        endtask
    endclass

    // =========================================================================
    // Random Sequence — fully randomised stimulus
    // =========================================================================
    class random_seq extends uvm_sequence #(counter_txn);
        `uvm_object_utils(random_seq)

        int unsigned num_txns = 256;

        function new(string name = "random_seq");
            super.new(name);
        endfunction

        task body();
            counter_txn txn;
            for (int i = 0; i < num_txns; i++) begin
                txn = counter_txn::type_id::create($sformatf("rand_%0d", i));
                start_item(txn);
                if (!txn.randomize())
                    `uvm_error("SEQ", "Randomization failed")
                finish_item(txn);
            end
        endtask
    endclass

    // =========================================================================
    // Enable Toggle Sequence — alternating enable/disable
    // =========================================================================
    class enable_toggle_seq extends uvm_sequence #(counter_txn);
        `uvm_object_utils(enable_toggle_seq)

        int unsigned num_txns = 64;

        function new(string name = "enable_toggle_seq");
            super.new(name);
        endfunction

        task body();
            counter_txn txn;
            for (int i = 0; i < num_txns; i++) begin
                txn = counter_txn::type_id::create($sformatf("tog_%0d", i));
                start_item(txn);
                txn.en       = (i % 2 == 0);  // Enable every other cycle
                txn.dir      = 0;
                txn.load     = 0;
                txn.load_val = 0;
                txn.saturate = 0;
                txn.delay    = 0;
                finish_item(txn);
            end
        endtask
    endclass

endpackage
