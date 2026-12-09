// Synchronous-friendly LEC model for sky130_fd_sc_hd__dlclkp_1 (applied identically to gold and gate)
module sky130_fd_sc_hd__dlclkp_1 (input CLK, input GATE, output GCLK);
    assign GCLK = CLK & GATE;
endmodule
