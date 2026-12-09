// Behavioural model of sky130_fd_sc_hd__dlclkp_1 for RTL SIMULATION / LINT ONLY.
// Never add this file to synthesis, P&R or gate-level simulation.
`timescale 1ns/1ps
module sky130_fd_sc_hd__dlclkp_1 (
    input  wire CLK,
    input  wire GATE,
    output wire GCLK
);
    reg gate_l;
    initial gate_l = 1'b0;
    always @(CLK or GATE) if (!CLK) gate_l <= GATE;   // latch transparent when CLK low
    assign GCLK = CLK & gate_l;
endmodule
