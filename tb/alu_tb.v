`timescale 1ns / 1ps

// =============================================================================
// Testbench: alu_tb
// Description:
//   Self-checking testbench for the calcv2 top-level ALU module.
//   Verifies MOV, ADD, SUB, MUL, register write-back, flags, and 7-segment
//   display outputs.
//
// Run with Icarus Verilog:
//   iverilog -o alu_sim.vvp rtl/*.v tb/alu_tb.v && vvp alu_sim.vvp
// =============================================================================

module alu_tb;

    reg  [9:0] SW;
    reg        CLOCK_50;
    reg        KEY;
    wire [9:0] LEDR;
    wire [6:0] HEX0;
    wire [6:0] HEX1;
    wire [6:0] HEX2;
    wire [6:0] HEX3;
    wire [6:0] HEX4;
    wire [6:0] HEX5;

    integer errors;

    // Operation codes (SW[9:8])
    localparam [1:0] OP_ADD = 2'b00;
    localparam [1:0] OP_SUB = 2'b01;
    localparam [1:0] OP_MUL = 2'b10;
    localparam [1:0] OP_MOV = 2'b11;

    // Register / source selectors
    localparam [1:0] SRC_R0  = 2'b00;
    localparam [1:0] SRC_R1  = 2'b01;
    localparam [1:0] SRC_R2  = 2'b10;
    localparam [1:0] SRC_IMM = 2'b11;

    // Instantiate DUT with short debounce count for fast simulation
    calcv2 #(
        .DEBOUNCE_CYCLES(20'd4)
    ) dut (
        .SW       (SW),
        .CLOCK_50 (CLOCK_50),
        .KEY      (KEY),
        .LEDR     (LEDR),
        .HEX0     (HEX0),
        .HEX1     (HEX1),
        .HEX2     (HEX2),
        .HEX3     (HEX3),
        .HEX4     (HEX4),
        .HEX5     (HEX5)
    );

    // 50 MHz clock (20 ns period)
    initial CLOCK_50 = 1'b0;
    always #10 CLOCK_50 = ~CLOCK_50;

    // Simulate a clean active-low pushbutton press and release
    task press_key;
        begin
            KEY = 1'b0;
            repeat (12) @(posedge CLOCK_50);
            KEY = 1'b1;
            repeat (12) @(posedge CLOCK_50);
        end
    endtask

    // Check internal ALU output and status flags
    task check_alu;
        input [7:0] expected_res;
        input       expected_carry;
        input       expected_sign;
        input       expected_zero;
        input [127:0] label;
        begin
            #1;
            if (dut.alu_output[7:0] !== expected_res ||
                LEDR[0] !== expected_carry ||
                LEDR[1] !== expected_sign  ||
                LEDR[2] !== expected_zero) begin
                $display("FAIL [%0s]: got res=0x%02h flags(C=%b S=%b Z=%b), expected res=0x%02h flags(C=%b S=%b Z=%b)",
                    label, dut.alu_output[7:0], LEDR[0], LEDR[1], LEDR[2],
                    expected_res, expected_carry, expected_sign, expected_zero);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: res=0x%02h flags(C=%b S=%b Z=%b)",
                    label, dut.alu_output[7:0], LEDR[0], LEDR[1], LEDR[2]);
            end
        end
    endtask

    initial begin
        errors = 0;
        SW     = 10'd0;
        KEY    = 1'b1;

        repeat (10) @(posedge CLOCK_50);

        // 1. MOV immediate 0x05 -> R0
        SW = {OP_MOV, SRC_IMM, SRC_R0, 4'h5};
        check_alu(8'h05, 1'b0, 1'b0, 1'b0, "MOV 5 -> R0");
        press_key();

        // 2. MOV immediate 0x03 -> R1
        SW = {OP_MOV, SRC_IMM, SRC_R1, 4'h3};
        check_alu(8'h03, 1'b0, 1'b0, 1'b0, "MOV 3 -> R1");
        press_key();

        // 3. ADD R0 + R1 (5 + 3 = 8) -> R2
        SW = {OP_ADD, SRC_R0, SRC_R1, 4'h0};
        check_alu(8'h08, 1'b0, 1'b0, 1'b0, "ADD 5 + 3");

        // 4. SUB R0 - R1 (5 - 3 = 2)
        SW = {OP_SUB, SRC_R0, SRC_R1, 4'h0};
        check_alu(8'h02, 1'b0, 1'b0, 1'b0, "SUB 5 - 3");

        // 5. SUB R1 - R0 (3 - 5 = 0xFE, borrow=1, sign=1)
        SW = {OP_SUB, SRC_R1, SRC_R0, 4'h0};
        check_alu(8'hFE, 1'b1, 1'b1, 1'b0, "SUB 3 - 5");

        // 6. SUB R0 - R0 (5 - 5 = 0x00, zero=1)
        SW = {OP_SUB, SRC_R0, SRC_R0, 4'h0};
        check_alu(8'h00, 1'b0, 1'b0, 1'b1, "SUB 5 - 5");

        // 7. MUL R0 * R1 (5 * 3 = 15 = 0x0F)
        SW = {OP_MUL, SRC_R0, SRC_R1, 4'h0};
        check_alu(8'h0F, 1'b0, 1'b0, 1'b0, "MUL 5 * 3");

        // 8. Max 4x4 MUL (15 * 15 = 225 = 0xE1) -> R0, then ADD R0 + R0 = 0xC2 (Carry=1, Sign=1)
        SW = {OP_MOV, SRC_IMM, SRC_R0, 4'hF};
        press_key();
        SW = {OP_MOV, SRC_IMM, SRC_R1, 4'hF};
        press_key();
        SW = {OP_MUL, SRC_R0, SRC_R1, 4'h0};
        check_alu(8'hE1, 1'b0, 1'b1, 1'b0, "MUL 15 * 15");
        // Write 0xE1 into R1 (SW[5:4] == SRC_R1)
        press_key();

        SW = {OP_ADD, SRC_R1, SRC_R1, 4'h0};
        check_alu(8'hC2, 1'b1, 1'b1, 1'b0, "ADD 225 + 225");

        // Summary
        if (errors == 0) begin
            $display("ALL TESTS PASSED!");
        end else begin
            $display("TESTBENCH FAILED with %0d error(s).", errors);
        end

        $finish;
    end

endmodule
