`timescale 1ns/1ps
// Clean, short demo testbench (~170 ns) for easy-to-explain waveforms.
// Demonstrates:
//   1. Async reset while clock is gated off (en=0)
//   2. Basic ALU ops (ADD, SUB, AND, OR, XOR, ADD-carry/zero) with en=1 (gclk pulsing)
//   3. Clock gating active (en=0): inputs toggle, gclk stays flat 0, output holds
//   4. Glitch immunity: brief en pulse while clk=1 is ignored by ICG latch
//   5. Re-enable (en=1): gclk resumes and new result is captured
module tb_wave;
    reg         clk   = 1'b0;
    reg         rst_n = 1'b1;
    reg         en    = 1'b0;
    reg  [15:0] a     = 16'h0000;
    reg  [15:0] b     = 16'h0000;
    reg  [3:0]  op    = 4'd0;

    wire [15:0] y;
    wire        flag_z, flag_c, flag_n, flag_v;
    wire        gclk = dut.gclk;

    alu16_top dut (
        .clk(clk), .rst_n(rst_n), .en(en),
        .a(a), .b(b), .op(op),
        .y(y), .flag_z(flag_z), .flag_c(flag_c), .flag_n(flag_n), .flag_v(flag_v)
    );

    always #5 clk = ~clk; // 100 MHz (10 ns period)

    task step;
        input        t_en;
        input [3:0]  t_op;
        input [15:0] t_a;
        input [15:0] t_b;
        begin
            @(negedge clk);
            en = t_en; op = t_op; a = t_a; b = t_b;
        end
    endtask

    initial begin
        $dumpfile("build/alu16_wave.vcd");
        $dumpvars(0, tb_wave);

        // 1) Async reset while clock is gated off (en=0)
        #1 rst_n = 1'b0;
        step(1'b0, 4'd0, 16'h0000, 16'h0000);
        @(negedge clk);
        rst_n = 1'b1;

        // 2) Active ALU operations (en=1, gclk pulses)
        step(1'b1, 4'd0, 16'h0010, 16'h0025); // ADD: 0010 + 0025 = 0035
        step(1'b1, 4'd1, 16'h0050, 16'h0020); // SUB: 0050 - 0020 = 0030
        step(1'b1, 4'd2, 16'hF0F0, 16'h0FF0); // AND: F0F0 & 0FF0 = 00F0
        step(1'b1, 4'd3, 16'hF000, 16'h000F); // OR : F000 | 000F = F00F
        step(1'b1, 4'd4, 16'hAAAA, 16'hFFFF); // XOR: AAAA ^ FFFF = 5555
        step(1'b1, 4'd0, 16'hFFFF, 16'h0001); // ADD: FFFF + 0001 = 0000 (Z=1, C=1)
        step(1'b1, 4'd0, 16'hFFFF, 16'h0001); // flush stage-2 so 0000 appears on y

        // 3) Clock gating active (en=0): inputs change every cycle, y MUST HOLD
        step(1'b0, 4'd0, 16'h1111, 16'h2222);
        step(1'b0, 4'd4, 16'hDEAD, 16'hBEEF);
        // Glitch test: en glitches 0->1->0 while clk is HIGH (must not trigger gclk)
        @(posedge clk); #2 en = 1'b1; #2 en = 1'b0;
        step(1'b0, 4'd1, 16'h9999, 16'h1111);
        step(1'b0, 4'd2, 16'hCAFE, 16'hBABE);

        // 4) Re-enable (en=1): gclk resumes, new ADD result appears after 2 cycles
        step(1'b1, 4'd0, 16'h1234, 16'h1111); // 1234 + 1111 = 2345
        step(1'b1, 4'd0, 16'h0000, 16'h0000);
        step(1'b1, 4'd0, 16'h0000, 16'h0000);

        @(posedge clk); #4;
        $display("WAVE_DONE y=%h z=%b c=%b", y, flag_z, flag_c);
        $finish;
    end
endmodule
