`timescale 1ns/1ps
module tb_activity;
    reg         clk = 1'b0;
    reg         rst_n = 1'b1;
    reg         en = 1'b0;
    reg  [15:0] a = 16'h0, b = 16'h0;
    reg  [3:0]  op = 4'h0;
    wire [15:0] y;
    wire        fz, fc, fn, fv;

    alu16_top dut (
        .clk(clk), .rst_n(rst_n), .en(en),
        .a(a), .b(b), .op(op),
        .y(y), .flag_z(fz), .flag_c(fc), .flag_n(fn), .flag_v(fv)
    );

    always #7.5 clk = ~clk; // 15 ns period (66.7 MHz) matching SDC

    integer duty = 50;
    integer cycles = 5000;
    integer i;
    reg [1023:0] vcd_file;

    initial begin
        if (!$value$plusargs("DUTY=%d", duty)) duty = 50;
        if (!$value$plusargs("CYCLES=%d", cycles)) cycles = 5000;
        if (!$value$plusargs("VCD=%s", vcd_file)) vcd_file = "build/activity.vcd";

        $dumpfile(vcd_file);
        $dumpvars(0, tb_activity.dut);

        #1 rst_n = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        for (i = 0; i < cycles; i = i + 1) begin
            @(negedge clk);
            en = ((i % 100) < duty) ? 1'b1 : 1'b0;
            a  = $random;
            b  = $random;
            op = $random;
        end

        @(posedge clk);
        #2;
        $finish;
    end
endmodule
