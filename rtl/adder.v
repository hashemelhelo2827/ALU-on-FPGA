// =============================================================================
// Module: full_adder & adder
// Description:
//   - full_adder: 1-bit full adder.
//   - adder:      8-bit ripple-carry adder producing a 9-bit sum (sum[8] = cout).
// =============================================================================

module full_adder (
    input  wire a,
    input  wire b,
    input  wire cin,
    output wire sum,
    output wire cout
);
    assign sum  = a ^ b ^ cin;
    assign cout = (a & b) | (a & cin) | (b & cin);
endmodule


module adder (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    output wire [8:0] sum
);
    wire [8:0] carry;

    assign carry[0] = cin;
    assign sum[8]   = carry[8];

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : gen_fa
            full_adder u_fa (
                .a    (a[i]),
                .b    (b[i]),
                .cin  (carry[i]),
                .sum  (sum[i]),
                .cout (carry[i + 1])
            );
        end
    endgenerate
endmodule
