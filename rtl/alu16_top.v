// alu16_top : low-power 16-bit ALU, 2-stage pipeline, clock gated.
//   stage 1 : a_q/b_q/op_q <= a/b/op
//   stage 2 : y/flags      <= ALU(a_q, b_q, op_q)
// en = pipeline-advance enable. en=0 -> gated clock does not pulse, ALL registers hold,
// and since a_q/b_q/op_q are frozen the ALU logic does not switch either (operand isolation).
// Latency = 2 enabled cycles. Async active-low reset clears every register (flags too).
// flag_n = y[15], flag_z = (y==0); flag_c / flag_v defined in alu16_core.v
// Build variants:
//   default           : ICG clock gating
//   -DNO_CLOCK_GATING : baseline (free-running clk + register enable) for power comparison
`timescale 1ns/1ps
module alu16_top (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        en,
    input  wire [15:0] a,
    input  wire [15:0] b,
    input  wire [3:0]  op,
    output reg  [15:0] y,
    output reg         flag_z,
    output reg         flag_c,
    output reg         flag_n,
    output reg         flag_v
);
`ifdef NO_CLOCK_GATING
    wire gclk = clk;
    wire adv  = en;
`else
    wire gclk;
    wire adv  = 1'b1;
    clock_gate u_clock_gate (.clk(clk), .en(en), .gclk(gclk));
`endif

    reg  [15:0] a_q, b_q;
    reg  [3:0]  op_q;
    wire [15:0] y_c;
    wire        c_c, v_c;

    alu16_core u_core (.a(a_q), .b(b_q), .op(op_q), .y(y_c), .c(c_c), .v(v_c));

    always @(posedge gclk or negedge rst_n) begin
        if (!rst_n) begin
            a_q    <= 16'h0000;
            b_q    <= 16'h0000;
            op_q   <= 4'h0;
            y      <= 16'h0000;
            flag_z <= 1'b0;
            flag_c <= 1'b0;
            flag_n <= 1'b0;
            flag_v <= 1'b0;
        end else if (adv) begin
            a_q    <= a;
            b_q    <= b;
            op_q   <= op;
            y      <= y_c;
            flag_z <= (y_c == 16'h0000);
            flag_c <= c_c;
            flag_n <= y_c[15];
            flag_v <= v_c;
        end
    end
endmodule
