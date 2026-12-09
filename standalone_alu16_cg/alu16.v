// 16-bit Low-Power ALU using Clock Gating
// Modes:
//   Default          : Glitch-free negative-latch + AND (behavioral ICG)
//   -DUSE_SKY130_ICG : SkyWater 130nm native ICG cell (sky130_fd_sc_hd__dlclkp_1)
//   -DNO_GATING      : Ungated baseline (clock always runs, enable gates data)
// Ops: 0 ADD, 1 SUB, 2 AND, 3 OR, 4 XOR, 5 NOT a, 6 SHL a, 7 SHR a
`timescale 1ns/1ps
module alu16 (
    input  wire        clk,
    input  wire        rst_n,     // active-low async reset
    input  wire        en,        // clock-gate enable
    input  wire [15:0] a,
    input  wire [15:0] b,
    input  wire [2:0]  op,
    output reg  [15:0] y,
    output reg         carry,     // carry out (SUB: borrow)
    output reg         zero       // y == 0
);
    wire gclk;
    wire load;

`ifdef NO_GATING
    // Baseline (no manual clock gating): clock always runs, enable gates data
    assign gclk = clk;
    assign load = en;
`elsif USE_SKY130_ICG
    // Dedicated Sky130 Integrated Clock Gating (ICG) standard cell
    sky130_fd_sc_hd__dlclkp_1 u_icg (
        .CLK  (clk),
        .GATE (en),
        .GCLK (gclk)
    );
    assign load = 1'b1;
`else
    // Glitch-free behavioral clock gate: negative-level latch + AND
    reg en_latch;
    initial en_latch = 1'b0;
    always @(clk or en) begin
        if (!clk)
            en_latch <= en;
    end
    assign gclk = clk & en_latch;
    assign load = 1'b1;
`endif

    reg [16:0] r;
    always @* begin
        case (op)
            3'd0:    r = {1'b0, a} + {1'b0, b};
            3'd1:    r = {1'b0, a} - {1'b0, b};
            3'd2:    r = {1'b0, a & b};
            3'd3:    r = {1'b0, a | b};
            3'd4:    r = {1'b0, a ^ b};
            3'd5:    r = {1'b0, ~a};
            3'd6:    r = {a, 1'b0};
            3'd7:    r = {a[0], 1'b0, a[15:1]};
            default: r = 17'd0;
        endcase
    end

    always @(posedge gclk or negedge rst_n) begin
        if (!rst_n) begin
            y     <= 16'd0;
            carry <= 1'b0;
            zero  <= 1'b0;
        end else if (load) begin
            y     <= r[15:0];
            carry <= r[16];
            zero  <= (r[15:0] == 16'd0);
        end
    end
endmodule
