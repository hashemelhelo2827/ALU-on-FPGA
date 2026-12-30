// =============================================================================
// Module: calcv2 (Top-Level)
// Description:
//   8-bit Arithmetic Logic Unit (ALU) with a 3-register file (R0-R2),
//   debounced write-back key, status flag LEDs, and 7-segment hex displays
//   targeting the Intel DE10-Lite FPGA board.
//
// Switch Mapping:
//   SW[9:8] - Operation select: 00=ADD, 01=SUB, 10=MUL (4x4), 11=MOV
//   SW[7:6] - Operand A source: 00=R0, 01=R1, 10=R2, 11=Immediate SW[3:0]
//   SW[5:4] - Operand B source & write destination: 00=R0, 01=R1, 10=R2, 11=0
//   SW[3:0] - 4-bit immediate value (when SW[7:6] == 2'b11)
//   KEY     - Active-low pushbutton to latch result into destination register
// =============================================================================

module calcv2 #(
    parameter DEBOUNCE_CYCLES = 20'd500_000  // 10 ms at 50 MHz
) (
    input  wire [9:0] SW,
    input  wire       CLOCK_50,
    input  wire       KEY,
    output wire [9:0] LEDR,
    output wire [6:0] HEX0,
    output wire [6:0] HEX1,
    output wire [6:0] HEX2,
    output wire [6:0] HEX3,
    output wire [6:0] HEX4,
    output wire [6:0] HEX5
);

    // -------------------------------------------------------------------------
    // Operation Codes & Display Constants
    // -------------------------------------------------------------------------
    localparam [1:0] OP_ADD = 2'b00;
    localparam [1:0] OP_SUB = 2'b01;
    localparam [1:0] OP_MUL = 2'b10;
    localparam [1:0] OP_MOV = 2'b11;

    localparam [6:0] SEG_OFF = 7'b1111111;
    localparam [6:0] SEG_A   = 7'b0001000;  // ADD
    localparam [6:0] SEG_S   = 7'b0010010;  // SUB
    localparam [6:0] SEG_N   = 7'b0101011;  // MUL
    localparam [6:0] SEG_E   = 7'b0000110;  // MOV

    // -------------------------------------------------------------------------
    // Internal Registers & Wires
    // -------------------------------------------------------------------------
    reg [7:0] R0 = 8'h00;
    reg [7:0] R1 = 8'h00;
    reg [7:0] R2 = 8'h00;

    reg [7:0] operand_A;
    reg [7:0] operand_B;
    reg [8:0] alu_output;

    reg flag_carry;
    reg flag_zero;
    reg flag_sign;
    reg [6:0] op_display;

    // 2-FF synchronizer + 10 ms debouncer for active-low KEY
    reg [19:0] sample_cnt      = 20'd0;
    reg        key_sync_0      = 1'b1;
    reg        key_sync_1      = 1'b1;
    reg        key_stable      = 1'b1;
    reg        key_stable_prev = 1'b1;

    wire       write_pulse;
    wire [8:0] add_output;
    wire [8:0] sub_output;
    wire [7:0] mul_output;

    // -------------------------------------------------------------------------
    // Pushbutton Synchronizer, Debouncer & Falling-Edge Pulse Generator
    // -------------------------------------------------------------------------
    always @(posedge CLOCK_50) begin
        key_sync_0 <= KEY;
        key_sync_1 <= key_sync_0;

        if (sample_cnt < DEBOUNCE_CYCLES - 1) begin
            sample_cnt <= sample_cnt + 20'd1;
        end else begin
            sample_cnt <= 20'd0;
            key_stable <= key_sync_1;
        end

        key_stable_prev <= key_stable;
    end

    assign write_pulse = (key_stable_prev == 1'b1) && (key_stable == 1'b0);

    // -------------------------------------------------------------------------
    // Arithmetic Sub-Modules
    // -------------------------------------------------------------------------
    adder u_adder (
        .a   (operand_A),
        .b   (operand_B),
        .cin (1'b0),
        .sum (add_output)
    );

    subtractor u_subtractor (
        .a    (operand_A),
        .b    (operand_B),
        .diff (sub_output)
    );

    multiply u_multiply (
        .a       (operand_A[3:0]),
        .b       (operand_B[3:0]),
        .product (mul_output)
    );

    // -------------------------------------------------------------------------
    // Operand Routing, ALU Multiplexer & Flag Generation
    // -------------------------------------------------------------------------
    always @(*) begin
        case (SW[7:6])
            2'b00:   operand_A = R0;
            2'b01:   operand_A = R1;
            2'b10:   operand_A = R2;
            default: operand_A = {4'b0000, SW[3:0]};
        endcase

        case (SW[5:4])
            2'b00:   operand_B = R0;
            2'b01:   operand_B = R1;
            2'b10:   operand_B = R2;
            default: operand_B = 8'h00;
        endcase

        case (SW[9:8])
            OP_ADD:  alu_output = add_output;
            OP_SUB:  alu_output = sub_output;
            OP_MUL:  alu_output = {1'b0, mul_output};
            OP_MOV:  alu_output = {1'b0, operand_A};
            default: alu_output = 9'd0;
        endcase

        flag_zero = (alu_output[7:0] == 8'h00);
        flag_sign = alu_output[7];

        case (SW[9:8])
            OP_ADD:  flag_carry = alu_output[8];
            OP_SUB:  flag_carry = (operand_A < operand_B);
            default: flag_carry = 1'b0;
        endcase
    end

    // -------------------------------------------------------------------------
    // Register File Write-Back
    // -------------------------------------------------------------------------
    always @(posedge CLOCK_50) begin
        if (write_pulse) begin
            case (SW[5:4])
                2'b00:   R0 <= alu_output[7:0];
                2'b01:   R1 <= alu_output[7:0];
                2'b10:   R2 <= alu_output[7:0];
                default: ;  // No write when SW[5:4] == 2'b11
            endcase
        end
    end

    // -------------------------------------------------------------------------
    // LED & 7-Segment Display Outputs
    // -------------------------------------------------------------------------
    assign LEDR[0]   = flag_carry;
    assign LEDR[1]   = flag_sign;
    assign LEDR[2]   = flag_zero;
    assign LEDR[9:3] = 7'b0000000;

    hex_decoder u_hex0 (.in(alu_output[3:0]), .out(HEX0));
    hex_decoder u_hex1 (.in(alu_output[7:4]), .out(HEX1));

    always @(*) begin
        case (SW[9:8])
            OP_ADD:  op_display = SEG_A;
            OP_SUB:  op_display = SEG_S;
            OP_MUL:  op_display = SEG_N;
            OP_MOV:  op_display = SEG_E;
            default: op_display = SEG_OFF;
        endcase
    end

    assign HEX2 = op_display;
    assign HEX3 = SEG_OFF;
    assign HEX4 = SEG_OFF;
    assign HEX5 = SEG_OFF;

endmodule
