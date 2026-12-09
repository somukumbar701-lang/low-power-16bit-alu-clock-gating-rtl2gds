// alu16_core : purely combinational 16-bit ALU
//  op  mnemonic  result                       C                          V
//  0   ADD       a + b                        carry out                  yes
//  1   SUB       a - b                        1 when a >= b (no borrow)  yes
//  2   AND       a & b                        0                          0
//  3   OR        a | b                        0                          0
//  4   XOR       a ^ b                        0                          0
//  5   NOT       ~a                           0                          0
//  6   NAND      ~(a & b)                     0                          0
//  7   NOR       ~(a | b)                     0                          0
//  8   SLL       a << b[3:0]                  last bit shifted out       0
//  9   SRL       a >> b[3:0] (logical)        last bit shifted out       0
//  10  SRA       a >>> b[3:0] (arithmetic)    last bit shifted out       0
//  11  INC       a + 1                        carry out                  yes
//  12  DEC       a - 1                        1 when a >= 1              yes
//  13  PASS      a                            0                          0
//  14  SLT       signed a < signed b -> 1/0   C,V from the subtract
//  15  SLTU      unsigned a < unsigned b      C,V from the subtract
// Shift amount 0 gives C = 0.
`timescale 1ns/1ps
module alu16_core (
    input  wire [15:0] a,
    input  wire [15:0] b,
    input  wire [3:0]  op,
    output reg  [15:0] y,
    output reg         c,
    output reg         v
);
    localparam [3:0] OP_ADD  = 4'd0,  OP_SUB  = 4'd1,  OP_AND = 4'd2,  OP_OR   = 4'd3,
                     OP_XOR  = 4'd4,  OP_NOT  = 4'd5,  OP_NAND= 4'd6,  OP_NOR  = 4'd7,
                     OP_SLL  = 4'd8,  OP_SRL  = 4'd9,  OP_SRA = 4'd10, OP_INC  = 4'd11,
                     OP_DEC  = 4'd12, OP_PASS = 4'd13, OP_SLT = 4'd14, OP_SLTU = 4'd15;

    // one shared adder/subtractor for ADD/SUB/INC/DEC/SLT/SLTU
    wire        is_incdec = (op == OP_INC) | (op == OP_DEC);
    wire        sub       = (op == OP_SUB) | (op == OP_DEC) | (op == OP_SLT) | (op == OP_SLTU);
    wire [15:0] opb       = is_incdec ? 16'd1 : b;
    wire [15:0] bx        = sub ? ~opb : opb;
    wire [16:0] sum       = {1'b0, a} + {1'b0, bx} + {16'b0, sub};
    wire        add_c     = sum[16];
    wire        add_v     = (a[15] == bx[15]) & (sum[15] != a[15]);

    // shifter
    wire [3:0]  sh     = b[3:0];
    wire [31:0] sll32  = {16'b0, a} << sh;
    wire [16:0] srl17  = {a, 1'b0} >> sh;
    wire [15:0] sra16  = $signed(a) >>> sh;

    always @* begin
        y = 16'h0000;
        c = 1'b0;
        v = 1'b0;
        case (op)
            OP_ADD, OP_SUB, OP_INC, OP_DEC: begin
                y = sum[15:0]; c = add_c; v = add_v;
            end
            OP_SLT:  begin y = {15'b0, sum[15] ^ add_v}; c = add_c; v = add_v; end
            OP_SLTU: begin y = {15'b0, ~add_c};          c = add_c; v = add_v; end
            OP_AND:  y = a & b;
            OP_OR:   y = a | b;
            OP_XOR:  y = a ^ b;
            OP_NOT:  y = ~a;
            OP_NAND: y = ~(a & b);
            OP_NOR:  y = ~(a | b);
            OP_PASS: y = a;
            OP_SLL:  begin y = sll32[15:0]; c = sll32[16]; end
            OP_SRL:  begin y = srl17[16:1]; c = srl17[0];  end
            OP_SRA:  begin y = sra16;       c = srl17[0];  end
            default: ;
        endcase
    end
endmodule
