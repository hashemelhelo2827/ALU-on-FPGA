// =============================================================================
// Module: subtractor
// Description:
//   8-bit subtractor using 2's complement addition: diff = a + (~b) + 1.
//   diff[7:0] is the 8-bit difference; diff[8] is the carry-out (~borrow).
// =============================================================================

module subtractor (
    input  wire [7:0] a,
    input  wire [7:0] b,
    output wire [8:0] diff
);
    wire [7:0] b_inv = ~b;

    adder u_adder (
        .a   (a),
        .b   (b_inv),
        .cin (1'b1),
        .sum (diff)
    );
endmodule
