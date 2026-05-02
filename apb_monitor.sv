//==============================================================================
// File        : apb_monitor.sv
// Project     : APB Slave Verification
// Description : APB bus monitor — passively observes the bus and captures
//               completed transactions. Feeds scoreboard via mailbox.
//==============================================================================

`timescale 1ns/1ps

class apb_monitor;

    //--------------------------------------------------------------------------
    // Virtual interface handle
    //--------------------------------------------------------------------------
    virtual apb_if.monitor_mp vif;

    //--------------------------------------------------------------------------
    // Mailbox to scoreboard
    //--------------------------------------------------------------------------
    mailbox #(apb_transaction) mon2scb;

    //--------------------------------------------------------------------------
    // Constructor
    //--------------------------------------------------------------------------
    function new(virtual apb_if.monitor_mp vif,
                 mailbox #(apb_transaction) mon2scb);
        this.vif     = vif;
        this.mon2scb = mon2scb;
    endfunction

    //--------------------------------------------------------------------------
    // Main monitor loop — run forever, capture each transaction
    //--------------------------------------------------------------------------
    task run();
        apb_transaction txn;
        forever begin
            // Wait for SETUP phase: PSEL=1, PENABLE=0
            @(vif.monitor_cb);
            if (vif.monitor_cb.PSEL && !vif.monitor_cb.PENABLE) begin

                txn       = new();
                txn.addr  = vif.monitor_cb.PADDR;
                txn.we    = vif.monitor_cb.PWRITE;
                txn.data  = vif.monitor_cb.PWDATA;

                // Wait for ACCESS phase: PSEL=1, PENABLE=1
                @(vif.monitor_cb);
                if (vif.monitor_cb.PSEL && vif.monitor_cb.PENABLE) begin

                    // Wait for PREADY
                    @(vif.monitor_cb);
                    if (vif.monitor_cb.PREADY) begin
                        // Capture read data and error
                        if (!txn.we)
                            txn.data = vif.monitor_cb.PRDATA;
                        txn.exp_pslverr = vif.monitor_cb.PSLVERR;

                        $display("[MON] Captured %s addr=0x%08h data=0x%08h PSLVERR=%b @ %0t",
                                 txn.we ? "WRITE" : "READ",
                                 txn.addr, txn.data, txn.exp_pslverr, $time);

                        // Send to scoreboard
                        mon2scb.put(txn);
                    end
                end
            end
        end
    endtask

endclass : apb_monitor
