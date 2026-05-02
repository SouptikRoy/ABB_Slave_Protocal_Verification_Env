//==============================================================================
// File        : apb_if.sv
// Project     : APB Slave Verification
// Description : SystemVerilog interface for APB bus signals.
//               Used to cleanly connect DUT to testbench components.
//==============================================================================

`timescale 1ns/1ps

interface apb_if (input logic PCLK, input logic PRESETn);

    // ── APB Signals ─────────────────────────────────────────────────────────
    logic        PSEL;
    logic        PENABLE;
    logic        PWRITE;
    logic [31:0] PADDR;
    logic [31:0] PWDATA;
    logic [31:0] PRDATA;
    logic        PREADY;
    logic        PSLVERR;

    // ── Master clocking block (driver uses this) ─────────────────────────────
    clocking master_cb @(posedge PCLK);
        default input  #1step;
        default output #1;
        output PSEL, PENABLE, PWRITE, PADDR, PWDATA;
        input  PRDATA, PREADY, PSLVERR;
    endclocking

    // ── Monitor clocking block (monitor uses this) ────────────────────────────
    clocking monitor_cb @(posedge PCLK);
        default input #1step;
        input PSEL, PENABLE, PWRITE, PADDR, PWDATA;
        input PRDATA, PREADY, PSLVERR;
    endclocking

    // ── Master modport ────────────────────────────────────────────────────────
    modport master_mp (
        clocking master_cb,
        input    PCLK, PRESETn
    );

    // ── Monitor modport ───────────────────────────────────────────────────────
    modport monitor_mp (
        clocking monitor_cb,
        input    PCLK, PRESETn
    );

    // ── Slave modport (connects to DUT) ───────────────────────────────────────
    modport slave_mp (
        input  PSEL, PENABLE, PWRITE, PADDR, PWDATA,
        output PRDATA, PREADY, PSLVERR,
        input  PCLK, PRESETn
    );

    //--------------------------------------------------------------------------
    // Protocol Assertions — SVA
    // These fire automatically on every simulation cycle
    //--------------------------------------------------------------------------

    // PENABLE must only be high when PSEL is high
    assert_penable_needs_psel:
        assert property (@(posedge PCLK) disable iff (!PRESETn)
            PENABLE |-> PSEL)
        else $error("[SVA FAIL] PENABLE asserted without PSEL at time %0t", $time);

    // PREADY must deassert after transfer (no permanent ready)
    assert_pready_pulses:
        assert property (@(posedge PCLK) disable iff (!PRESETn)
            (PREADY && !PSEL) |=> !PREADY)
        else $error("[SVA FAIL] PREADY stayed high after PSEL deasserted at time %0t", $time);

    // PADDR must not change during ACCESS phase
    assert_paddr_stable:
        assert property (@(posedge PCLK) disable iff (!PRESETn)
            (PSEL && PENABLE) |-> $stable(PADDR))
        else $error("[SVA FAIL] PADDR changed during ACCESS phase at time %0t", $time);

    // PWDATA must not change during ACCESS phase on writes
    assert_pwdata_stable:
        assert property (@(posedge PCLK) disable iff (!PRESETn)
            (PSEL && PENABLE && PWRITE) |-> $stable(PWDATA))
        else $error("[SVA FAIL] PWDATA changed during write ACCESS phase at time %0t", $time);

    // PSLVERR must not assert without PREADY
    assert_pslverr_with_pready:
        assert property (@(posedge PCLK) disable iff (!PRESETn)
            PSLVERR |-> PREADY)
        else $error("[SVA FAIL] PSLVERR asserted without PREADY at time %0t", $time);

endinterface : apb_if
