// clock_gate : glitch-free integrated clock gate (latch + AND).
// Instantiates the sky130 ICG cell directly. Latch is transparent while clk is low,
// so en only has to be stable before the rising edge and cannot make a runt pulse.
//  RTL sim / lint : models/sky130_icg_sim_model.v provides a behavioural cell
//  Synthesis / P&R / gate-level sim : the real library cell is used
`timescale 1ns/1ps
module clock_gate (
    input  wire clk,
    input  wire en,
    output wire gclk
);
    sky130_fd_sc_hd__dlclkp_1 u_icg (
        .CLK (clk),
        .GATE(en),
        .GCLK(gclk)
    );
endmodule
