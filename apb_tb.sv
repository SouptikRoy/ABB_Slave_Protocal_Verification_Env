//==============================================================================
// File        : apb_tb.sv
// Project     : APB Slave Verification
// Description : Top-level testbench. Instantiates DUT + interface, runs
//               directed and constrained-random tests via driver/monitor/
//               scoreboard. Based on waveforms validated in Vivado xsim.
//
// Tests:
//   1. Directed write to all 4 registers (DEADBEEF, CAFEBABE, 12345678, ABCDABCD)
//   2. Read-back all 4 registers and compare
//   3. Invalid address write — verify PSLVERR
//   4. Constrained-random read/write sequence
//   5. Back-to-back transfers
//==============================================================================

`timescale 1ns/1ps

`include "apb_transaction.sv"
`include "apb_driver.sv"
`include "apb_monitor.sv"
`include "apb_scoreboard.sv"

module apb_tb;

    //--------------------------------------------------------------------------
    // Clock & Reset
    //--------------------------------------------------------------------------
    logic PCLK;
    logic PRESETn;

    // 100 MHz clock (10ns period)
    initial  PCLK = 1'b0;
    always #5 PCLK = ~PCLK;

    //--------------------------------------------------------------------------
    // Interface instantiation
    //--------------------------------------------------------------------------
    apb_if apb_bus (.PCLK(PCLK), .PRESETn(PRESETn));

    //--------------------------------------------------------------------------
    // DUT instantiation
    //--------------------------------------------------------------------------
    apb_slave dut (
        .PCLK    (PCLK),
        .PRESETn (PRESETn),
        .PSEL    (apb_bus.PSEL),
        .PENABLE (apb_bus.PENABLE),
        .PWRITE  (apb_bus.PWRITE),
        .PADDR   (apb_bus.PADDR),
        .PWDATA  (apb_bus.PWDATA),
        .PRDATA  (apb_bus.PRDATA),
        .PREADY  (apb_bus.PREADY),
        .PSLVERR (apb_bus.PSLVERR)
    );

    //--------------------------------------------------------------------------
    // Testbench components
    //--------------------------------------------------------------------------
    apb_driver                    driver;
    apb_monitor                   monitor;
    apb_scoreboard                scoreboard;
    mailbox #(apb_transaction)    mon2scb;

    //--------------------------------------------------------------------------
    // Build phase
    //--------------------------------------------------------------------------
    initial begin
        // Create mailbox
        mon2scb    = new();

        // Create components
        driver     = new(apb_bus.master_mp);
        monitor    = new(apb_bus.monitor_mp, mon2scb);
        scoreboard = new(mon2scb);

        // Start monitor and scoreboard in background
        fork
            monitor.run();
            scoreboard.run();
        join_none

        // Run tests
        run_reset();
        run_directed_tests();
        run_random_tests();
        run_back_to_back_test();
        run_error_test();

        // Wait for all transactions to complete
        repeat(10) @(posedge PCLK);

        // Print final report
        scoreboard.report();
        $finish;
    end

    //--------------------------------------------------------------------------
    // Task: Apply reset
    //--------------------------------------------------------------------------
    task run_reset();
        $display("\n[TB] ====== Applying Reset ======");
        driver.idle();
        PRESETn = 1'b0;
        repeat(4) @(posedge PCLK);
        #1;
        PRESETn = 1'b1;
        repeat(2) @(posedge PCLK);
        $display("[TB] Reset released\n");
    endtask

    //--------------------------------------------------------------------------
    // Task: Directed tests (matching observed waveform values)
    //--------------------------------------------------------------------------
    task run_directed_tests();
        logic [31:0] rdata;
        $display("[TB] ====== Directed Tests ======");

        // Write sequence — matches waveform: DEADBEEF, CAFEBABE, 12345678, ABCDABCD
        driver.drive_write(32'h00000000, 32'hDEADBEEF);
        driver.drive_write(32'h00000004, 32'hCAFEBABE);
        driver.drive_write(32'h00000008, 32'h12345678);
        driver.drive_write(32'h0000000C, 32'hABCDABCD);

        // Read-back sequence
        driver.drive_read(32'h00000000, rdata);
        driver.drive_read(32'h00000004, rdata);
        driver.drive_read(32'h00000008, rdata);
        driver.drive_read(32'h0000000C, rdata);

        $display("[TB] Directed tests complete\n");
    endtask

    //--------------------------------------------------------------------------
    // Task: Constrained-random tests
    //--------------------------------------------------------------------------
    task run_random_tests();
        apb_transaction txn;
        logic [31:0] rdata;

        $display("[TB] ====== Random Tests (20 transactions) ======");
        repeat(20) begin
            txn = new();
            if (!txn.randomize())
                $error("[TB] Randomization failed!");
            driver.drive(txn);
        end
        $display("[TB] Random tests complete\n");
    endtask

    //--------------------------------------------------------------------------
    // Task: Back-to-back transfers (PSEL stays high)
    //--------------------------------------------------------------------------
    task run_back_to_back_test();
        $display("[TB] ====== Back-to-Back Transfer Test ======");

        // Back-to-back: keep PSEL high between transfers
        @(posedge PCLK); #1;
        apb_bus.PSEL    = 1'b1; apb_bus.PENABLE = 1'b0;
        apb_bus.PWRITE  = 1'b1; apb_bus.PADDR   = 32'h00;
        apb_bus.PWDATA  = 32'hAAAAAAAA;

        @(posedge PCLK); #1;
        apb_bus.PENABLE = 1'b1;

        // Go directly back to SETUP (PSEL stays high)
        @(posedge PCLK); #1;
        apb_bus.PENABLE = 1'b0;
        apb_bus.PADDR   = 32'h04;
        apb_bus.PWDATA  = 32'hBBBBBBBB;

        @(posedge PCLK); #1;
        apb_bus.PENABLE = 1'b1;

        @(posedge PCLK); #1;
        apb_bus.PSEL    = 1'b0;
        apb_bus.PENABLE = 1'b0;
        apb_bus.PWRITE  = 1'b0;

        $display("[TB] Back-to-back test complete\n");
    endtask

    //--------------------------------------------------------------------------
    // Task: Error injection test (invalid address → PSLVERR)
    //--------------------------------------------------------------------------
    task run_error_test();
        logic [31:0] rdata;
        $display("[TB] ====== Error Injection Test ======");

        // Invalid address — matches waveform: ff000000 / bad0bad0
        driver.drive_write(32'hFF000000, 32'hBAD0BAD0);

        // Another invalid address
        driver.drive_write(32'h10000000, 32'hDEAD1234);

        $display("[TB] Error tests complete\n");
    endtask

    //--------------------------------------------------------------------------
    // Waveform dump
    //--------------------------------------------------------------------------
    initial begin
        $dumpfile("sim/waves/apb_tb.vcd");
        $dumpvars(0, apb_tb);
    end

endmodule : apb_tb
