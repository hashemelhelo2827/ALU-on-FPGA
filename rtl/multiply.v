// =============================================================================
// Module: partial_product & multiply
// Description:
//   - partial_product: Generates one shifted partial product (a << shift) & b_bit.
//   - multiply:        4-bit x 4-bit shift-and-add unsigned multiplier producing
//                      an 8-bit product (max 15 * 15 = 225).
// =============================================================================

module partial_product (
    input  wire [3:0] a,
    input  wire       b_bit,
    input  wire [2:0] shift,
    output wire [7:0] prod
);
    wire [7:0] shifted = {4'b0000, a} << shift;

    genvar i;
    generate
        for (i = 0; i < 8; i = i + 1) begin : gen_and
            assign prod[i] = shifted[i] & b_bit;
        end
    endgenerate
endmodule


module multiply (
    input  wire [3:0] a,
    input  wire [3:0] b,
    output wire [7:0] product
);
    wire [7:0] pp0, pp1, pp2, pp3;
    wire [8:0] sum_low, sum_high, sum_total;

    partial_product u_pp0 (.a(a), .b_bit(b[0]), .shift(3'd0), .prod(pp0));
    partial_product u_pp1 (.a(a), .b_bit(b[1]), .shift(3'd1), .prod(pp1));
    partial_product u_pp2 (.a(a), .b_bit(b[2]), .shift(3'd2), .prod(pp2));
    partial_product u_pp3 (.a(a), .b_bit(b[3]), .shift(3'd3), .prod(pp3));

    adder u_add_low   (.a(pp0),          .b(pp1),           .cin(1'b0), .sum(sum_low));
    adder u_add_high  (.a(pp2),          .b(pp3),           .cin(1'b0), .sum(sum_high));
    adder u_add_total (.a(sum_low[7:0]), .b(sum_high[7:0]), .cin(1'b0), .sum(sum_total));

    assign product = sum_total[7:0];
endmodule
