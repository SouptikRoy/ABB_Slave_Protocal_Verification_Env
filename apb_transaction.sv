//==============================================================================
// File        : apb_transaction.sv
// Project     : APB Slave Verification
// Description : APB transaction object — represents one APB transfer.
//               Used by driver (to send) and scoreboard (to check).
//==============================================================================

`timescale 1ns/1ps

class apb_transaction;

    //--------------------------------------------------------------------------
    // Transaction fields
    //--------------------------------------------------------------------------
    rand logic [31:0] addr;     // Transfer address
    rand logic [31:0] data;     // Write or read data
    rand logic        we;       // 1 = write, 0 = read

    // Expected response (set by scoreboard)
    logic [31:0] exp_rdata;
    logic        exp_pslverr;

    //--------------------------------------------------------------------------
    // Constraints
    //--------------------------------------------------------------------------

    // Valid address range: 0x00 to 0x0C (4 registers × 4 bytes)
    constraint c_valid_addr {
        addr inside {32'h00, 32'h04, 32'h08, 32'h0C};
    }

    // Error injection: invalid address (upper bits non-zero)
    constraint c_invalid_addr {
        addr[31:4] != '0;
    }

    // Default: use valid addresses (override with c_invalid_addr)
    constraint c_addr_default {
        addr inside {32'h00, 32'h04, 32'h08, 32'h0C};
    }

    // Mix of reads and writes
    constraint c_rw_mix {
        we dist {1 := 70, 0 := 30};  // 70% writes, 30% reads
    }

    //--------------------------------------------------------------------------
    // Utility methods
    //--------------------------------------------------------------------------

    // Print transaction contents
    function void print(string tag = "TXN");
        $display("[%s] %s addr=0x%08h data=0x%08h exp_pslverr=%b @ %0t",
                 tag,
                 we ? "WRITE" : "READ ",
                 addr, data, exp_pslverr, $time);
    endfunction

    // Deep copy
    function apb_transaction copy();
        apb_transaction t = new();
        t.addr        = this.addr;
        t.data        = this.data;
        t.we          = this.we;
        t.exp_rdata   = this.exp_rdata;
        t.exp_pslverr = this.exp_pslverr;
        return t;
    endfunction

    // Compare two transactions
    function bit compare(apb_transaction t);
        return (this.addr == t.addr &&
                this.data == t.data &&
                this.we   == t.we);
    endfunction

endclass : apb_transaction
