//==============================================================================
// File        : apb_scoreboard.sv
// Project     : APB Slave Verification
// Description : Self-checking scoreboard. Maintains a golden register model,
//               compares DUT responses against expected values, and tracks
//               functional coverage.
//==============================================================================

`timescale 1ns/1ps

class apb_scoreboard;

    //--------------------------------------------------------------------------
    // Mailbox from monitor
    //--------------------------------------------------------------------------
    mailbox #(apb_transaction) mon2scb;

    //--------------------------------------------------------------------------
    // Golden register model — mirrors DUT reg_file
    //--------------------------------------------------------------------------
    logic [31:0] ref_model [0:3];

    //--------------------------------------------------------------------------
    // Statistics
    //--------------------------------------------------------------------------
    int pass_count;
    int fail_count;
    int total_count;

    //--------------------------------------------------------------------------
    // Functional Coverage
    //--------------------------------------------------------------------------
    covergroup apb_coverage;

        // Cover read vs write
        cp_direction: coverpoint txn_we {
            bins write = {1};
            bins read  = {0};
        }

        // Cover all 4 register addresses
        cp_addr: coverpoint txn_addr {
            bins reg0 = {32'h00};
            bins reg1 = {32'h04};
            bins reg2 = {32'h08};
            bins reg3 = {32'h0C};
            bins invalid = default;
        }

        // Cover error response
        cp_pslverr: coverpoint txn_pslverr {
            bins no_error = {0};
            bins error    = {1};
        }

        // Cross: direction × address
        cx_dir_addr: cross cp_direction, cp_addr;

        // Cover data boundary values
        cp_data: coverpoint txn_data {
            bins zero    = {32'h00000000};
            bins all_one = {32'hFFFFFFFF};
            bins others  = default;
        }

    endgroup

    // Coverage variables (updated before sampling)
    logic        txn_we;
    logic [31:0] txn_addr;
    logic        txn_pslverr;
    logic [31:0] txn_data;

    //--------------------------------------------------------------------------
    // Constructor
    //--------------------------------------------------------------------------
    function new(mailbox #(apb_transaction) mon2scb);
        this.mon2scb   = mon2scb;
        this.pass_count  = 0;
        this.fail_count  = 0;
        this.total_count = 0;
        // Init reference model
        foreach (ref_model[i]) ref_model[i] = 32'h0;
        // Create covergroup
        apb_coverage = new();
    endfunction

    //--------------------------------------------------------------------------
    // Main scoreboard loop
    //--------------------------------------------------------------------------
    task run();
        apb_transaction txn;
        forever begin
            mon2scb.get(txn);
            total_count++;

            // Update coverage variables and sample
            txn_we      = txn.we;
            txn_addr    = txn.addr;
            txn_pslverr = txn.exp_pslverr;
            txn_data    = txn.data;
            apb_coverage.sample();

            // Check transaction
            if (txn.exp_pslverr) begin
                check_error(txn);
            end else if (txn.we) begin
                check_write(txn);
            end else begin
                check_read(txn);
            end
        end
    endtask

    //--------------------------------------------------------------------------
    // Check write transaction — update ref model
    //--------------------------------------------------------------------------
    task check_write(apb_transaction txn);
        int idx = txn.addr[3:2];
        ref_model[idx] = txn.data;
        $display("[SCB] WRITE PASS addr=0x%08h data=0x%08h reg[%0d] updated",
                 txn.addr, txn.data, idx);
        pass_count++;
    endtask

    //--------------------------------------------------------------------------
    // Check read transaction — compare against ref model
    //--------------------------------------------------------------------------
    task check_read(apb_transaction txn);
        int     idx      = txn.addr[3:2];
        logic [31:0] exp = ref_model[idx];

        if (txn.data === exp) begin
            $display("[SCB] READ  PASS addr=0x%08h data=0x%08h (expected=0x%08h)",
                     txn.addr, txn.data, exp);
            pass_count++;
        end else begin
            $error("[SCB] READ  FAIL addr=0x%08h got=0x%08h expected=0x%08h @ %0t",
                   txn.addr, txn.data, exp, $time);
            fail_count++;
        end
    endtask

    //--------------------------------------------------------------------------
    // Check error transaction — PSLVERR must be set
    //--------------------------------------------------------------------------
    task check_error(apb_transaction txn);
        if (txn.exp_pslverr === 1'b1) begin
            $display("[SCB] ERROR PASS addr=0x%08h PSLVERR correctly asserted",
                     txn.addr);
            pass_count++;
        end else begin
            $error("[SCB] ERROR FAIL addr=0x%08h expected PSLVERR but got 0 @ %0t",
                   txn.addr, $time);
            fail_count++;
        end
    endtask

    //--------------------------------------------------------------------------
    // Print final report
    //--------------------------------------------------------------------------
    function void report();
        $display("");
        $display("╔══════════════════════════════════════╗");
        $display("║         SCOREBOARD REPORT            ║");
        $display("╠══════════════════════════════════════╣");
        $display("║  Total transactions : %4d            ║", total_count);
        $display("║  PASSED             : %4d            ║", pass_count);
        $display("║  FAILED             : %4d            ║", fail_count);
        $display("╠══════════════════════════════════════╣");
        if (fail_count == 0)
            $display("║  STATUS : *** ALL TESTS PASSED ***   ║");
        else
            $display("║  STATUS : *** %0d FAILURES FOUND ***  ║", fail_count);
        $display("╚══════════════════════════════════════╝");
        $display("  Functional Coverage: %0.1f%%",
                 apb_coverage.get_coverage());
        $display("");
    endfunction

endclass : apb_scoreboard
