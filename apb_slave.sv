//==============================================================================
// File        : apb_slave.sv
// Project     : APB Slave Verification
// Author      : DV Jr VLSI Engineer
// Description : Simple APB3 compliant slave with 4x32-bit register file.
//               Implements IDLE → SETUP → ACCESS state machine per ARM spec.
// Standards   : ARM AMBA APB Protocol Specification (IHI0024)
//==============================================================================

`timescale 1ns/1ps
`default_nettype none

module apb_slave (
    // ── Clock & Reset ──────────────────────────────────────────────────────
    input  logic        PCLK,       // APB clock
    input  logic        PRESETn,    // Active-low synchronous reset

    // ── APB Master → Slave ─────────────────────────────────────────────────
    input  logic        PSEL,       // Slave select
    input  logic        PENABLE,    // Transfer enable (2nd cycle)
    input  logic        PWRITE,     // 1 = write, 0 = read
    input  logic [31:0] PADDR,      // Address bus
    input  logic [31:0] PWDATA,     // Write data bus

    // ── APB Slave → Master ─────────────────────────────────────────────────
    output logic [31:0] PRDATA,     // Read data bus
    output logic        PREADY,     // Slave ready
    output logic        PSLVERR     // Slave error response
);

    //--------------------------------------------------------------------------
    // Parameters
    //--------------------------------------------------------------------------
    localparam int NUM_REGS   = 4;
    localparam int ADDR_WIDTH = 4;   // covers 0x00–0x0C

    //--------------------------------------------------------------------------
    // Internal register file — 4 x 32-bit
    //--------------------------------------------------------------------------
    logic [31:0] reg_file [0:NUM_REGS-1];

    //--------------------------------------------------------------------------
    // APB State Machine — 3 states per ARM APB spec
    //--------------------------------------------------------------------------
    typedef enum logic [1:0] {
        IDLE   = 2'b00,
        SETUP  = 2'b01,
        ACCESS = 2'b10
    } apb_state_t;

    apb_state_t state, next_state;

    // ── State register (sequential) ─────────────────────────────────────────
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn)
            state <= IDLE;
        else
            state <= next_state;
    end

    // ── Next-state logic (combinational) ────────────────────────────────────
    always_comb begin
        case (state)
            IDLE   : next_state = PSEL                  ? SETUP  : IDLE;
            SETUP  : next_state =                          ACCESS;
            ACCESS : next_state = (PREADY &&  PSEL)     ? SETUP  :
                                  (PREADY && !PSEL)      ? IDLE   : ACCESS;
            default: next_state = IDLE;
        endcase
    end

    //--------------------------------------------------------------------------
    // Output + register read/write logic (sequential)
    //--------------------------------------------------------------------------
    always_ff @(posedge PCLK or negedge PRESETn) begin
        if (!PRESETn) begin
            PRDATA  <= 32'h0;
            PREADY  <= 1'b0;
            PSLVERR <= 1'b0;
            for (int i = 0; i < NUM_REGS; i++)
                reg_file[i] <= 32'h0;
        end
        else if (state == ACCESS && PENABLE) begin
            PREADY <= 1'b1;
            // Address range check — valid: 0x00 to 0x0C only
            if (PADDR[31:ADDR_WIDTH] != '0) begin
                PSLVERR <= 1'b1;    // Out-of-range address → error
            end
            else begin
                PSLVERR <= 1'b0;
                if (PWRITE)
                    reg_file[PADDR[3:2]] <= PWDATA;        // Write path
                else
                    PRDATA <= reg_file[PADDR[3:2]];        // Read path
            end
        end
        else begin
            PREADY  <= 1'b0;
            PSLVERR <= 1'b0;
        end
    end

endmodule : apb_slave

`default_nettype wire
