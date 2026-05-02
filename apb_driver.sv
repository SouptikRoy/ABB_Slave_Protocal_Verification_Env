//==============================================================================
// File        : apb_driver.sv
// Project     : APB Slave Verification
// Description : APB bus driver — drives stimulus onto the DUT via the
//               APB interface. Implements SETUP → ACCESS protocol timing.
//==============================================================================

`timescale 1ns/1ps

class apb_driver;

    //--------------------------------------------------------------------------
    // Virtual interface handle
    //--------------------------------------------------------------------------
    virtual apb_if.master_mp vif;

    //--------------------------------------------------------------------------
    // Constructor
    //--------------------------------------------------------------------------
    function new(virtual apb_if.master_mp vif);
        this.vif = vif;
    endfunction

    //--------------------------------------------------------------------------
    // Drive one APB write transaction
    //--------------------------------------------------------------------------
    task drive_write(input logic [31:0] addr, data);
        // ── SETUP phase ──────────────────────────────────────────────────────
        @(vif.master_cb);
        vif.master_cb.PSEL    <= 1'b1;
        vif.master_cb.PENABLE <= 1'b0;
        vif.master_cb.PWRITE  <= 1'b1;
        vif.master_cb.PADDR   <= addr;
        vif.master_cb.PWDATA  <= data;

        // ── ACCESS phase ─────────────────────────────────────────────────────
        @(vif.master_cb);
        vif.master_cb.PENABLE <= 1'b1;

        // ── Wait for PREADY ───────────────────────────────────────────────────
        @(vif.master_cb);

        // ── Release bus ───────────────────────────────────────────────────────
        vif.master_cb.PSEL    <= 1'b0;
        vif.master_cb.PENABLE <= 1'b0;
        vif.master_cb.PWRITE  <= 1'b0;

        $display("[DRV] WRITE addr=0x%08h data=0x%08h @ %0t", addr, data, $time);
    endtask

    //--------------------------------------------------------------------------
    // Drive one APB read transaction
    //--------------------------------------------------------------------------
    task drive_read(input logic [31:0] addr, output logic [31:0] rdata);
        // ── SETUP phase ──────────────────────────────────────────────────────
        @(vif.master_cb);
        vif.master_cb.PSEL    <= 1'b1;
        vif.master_cb.PENABLE <= 1'b0;
        vif.master_cb.PWRITE  <= 1'b0;
        vif.master_cb.PADDR   <= addr;

        // ── ACCESS phase ─────────────────────────────────────────────────────
        @(vif.master_cb);
        vif.master_cb.PENABLE <= 1'b1;

        // ── Sample PRDATA when PREADY ─────────────────────────────────────────
        @(vif.master_cb);
        rdata = vif.master_cb.PRDATA;

        // ── Release bus ───────────────────────────────────────────────────────
        vif.master_cb.PSEL    <= 1'b0;
        vif.master_cb.PENABLE <= 1'b0;

        $display("[DRV] READ  addr=0x%08h data=0x%08h @ %0t", addr, rdata, $time);
    endtask

    //--------------------------------------------------------------------------
    // Drive from transaction object
    //--------------------------------------------------------------------------
    task drive(apb_transaction txn);
        if (txn.we)
            drive_write(txn.addr, txn.data);
        else begin
            logic [31:0] rdata;
            drive_read(txn.addr, rdata);
            txn.data = rdata;
        end
    endtask

    //--------------------------------------------------------------------------
    // Reset bus to idle state
    //--------------------------------------------------------------------------
    task idle();
        vif.master_cb.PSEL    <= 1'b0;
        vif.master_cb.PENABLE <= 1'b0;
        vif.master_cb.PWRITE  <= 1'b0;
        vif.master_cb.PADDR   <= 32'h0;
        vif.master_cb.PWDATA  <= 32'h0;
    endtask

endclass : apb_driver
