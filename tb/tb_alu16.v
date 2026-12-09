// tb_alu16 : self-checking testbench (RTL, baseline and gate-level)
//  - independent integer reference model of the 2-stage pipeline
//  - phases: reset, directed (16 ops x 14x14 corner operands), enable-off hold test,
//    enable glitches while clk high, constrained random, mid-run async reset pulses
//  - every cycle checked with !==  (X/Z = mismatch)
//  - functional coverage: every opcode executed + flag-vs-opcode table
//  - RTL only (+define RTL_CHECKS): gclk edge count == enabled clk edge count
// plusargs: +NRAND=<n> (default 20000)  +VCD (dump tb_alu16.vcd)
// Result line: TB_PASS ... or TB_FAIL ...
`timescale 1ns/1ps
module tb_alu16;
    localparam HP  = 50;   // half clock period (ns)
    localparam CHK = 40;   // output check, ns after rising edge
    localparam GLT = 30;   // enable glitch, ns after rising edge (clk still high)

    reg         clk = 1'b0, rst_n = 1'b1, en = 1'b0;
    reg  [15:0] a = 16'h0, b = 16'h0;
    reg  [3:0]  op = 4'h0;
    wire [15:0] y;
    wire        fz, fc, fn, fv;

    alu16_top dut (.clk(clk), .rst_n(rst_n), .en(en), .a(a), .b(b), .op(op),
                   .y(y), .flag_z(fz), .flag_c(fc), .flag_n(fn), .flag_v(fv));

    always #HP clk = ~clk;

    function [17:0] ref_alu;            // returns {v, c, y[15:0]}
        input [15:0] fa;
        input [15:0] fb;
        input [3:0]  fop;
        integer ia, ib, sa, sb, r;
        reg [15:0] ry;
        reg        rc, rv;
        reg [3:0]  s;
        begin
            ia = fa;  ib = fb;
            sa = fa[15] ? (ia - 65536) : ia;
            sb = fb[15] ? (ib - 65536) : ib;
            s  = fb[3:0];
            ry = 16'h0; rc = 1'b0; rv = 1'b0;
            case (fop)
                0:  begin r = ia + ib; ry = r; rc = (r > 65535);
                          r = sa + sb; rv = (r > 32767) || (r < -32768); end
                1:  begin r = ia - ib; ry = r; rc = (ia >= ib);
                          r = sa - sb; rv = (r > 32767) || (r < -32768); end
                2:  ry = fa & fb;
                3:  ry = fa | fb;
                4:  ry = fa ^ fb;
                5:  ry = ~fa;
                6:  ry = ~(fa & fb);
                7:  ry = ~(fa | fb);
                8:  begin r = ia << s; ry = r; rc = (s != 0) ? r[16] : 1'b0; end
                9:  begin r = ia >> s; ry = r; rc = (s != 0) ? ((ia >> (s - 1)) & 1) : 1'b0; end
                10: begin r = sa >>> s; ry = r; rc = (s != 0) ? ((ia >> (s - 1)) & 1) : 1'b0; end
                11: begin r = ia + 1; ry = r; rc = (r > 65535);
                          r = sa + 1; rv = (r > 32767); end
                12: begin r = ia - 1; ry = r; rc = (ia >= 1);
                          r = sa - 1; rv = (r < -32768); end
                13: ry = fa;
                14: begin ry = (sa < sb) ? 16'd1 : 16'd0; rc = (ia >= ib);
                          r = sa - sb; rv = (r > 32767) || (r < -32768); end
                15: begin ry = (ia < ib) ? 16'd1 : 16'd0; rc = (ia >= ib);
                          r = sa - sb; rv = (r > 32767) || (r < -32768); end
            endcase
            ref_alu = {rv, rc, ry};
        end
    endfunction

    // cycle-accurate pipeline model
    reg [15:0] m_a, m_b, m_y;
    reg [3:0]  m_op;
    reg        m_z, m_c, m_n, m_v;
    reg [17:0] mr;
    integer    cov_op [0:15];
    integer    cov1   [0:63];     // index = op*4 + flag (0:z 1:c 2:n 3:v)
    integer    cov0   [0:63];
    integer    k;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            m_a = 0; m_b = 0; m_op = 0; m_y = 0;
            m_z = 0; m_c = 0; m_n = 0; m_v = 0;
        end else if (en) begin
            mr  = ref_alu(m_a, m_b, m_op);
            m_y = mr[15:0];  m_c = mr[16];  m_v = mr[17];
            m_z = (mr[15:0] == 16'h0);  m_n = mr[15];
            cov_op[m_op] = cov_op[m_op] + 1;
            if (m_z) cov1[m_op*4+0] = cov1[m_op*4+0] + 1; else cov0[m_op*4+0] = cov0[m_op*4+0] + 1;
            if (m_c) cov1[m_op*4+1] = cov1[m_op*4+1] + 1; else cov0[m_op*4+1] = cov0[m_op*4+1] + 1;
            if (m_n) cov1[m_op*4+2] = cov1[m_op*4+2] + 1; else cov0[m_op*4+2] = cov0[m_op*4+2] + 1;
            if (m_v) cov1[m_op*4+3] = cov1[m_op*4+3] + 1; else cov0[m_op*4+3] = cov0[m_op*4+3] + 1;
            m_a = a;  m_b = b;  m_op = op;
        end
    end

    // checker
    integer errors = 0, checks = 0;
    always @(posedge clk) begin
        #CHK;
        checks = checks + 1;
        if ({y, fz, fc, fn, fv} !== {m_y, m_z, m_c, m_n, m_v}) begin
            errors = errors + 1;
            if (errors <= 20)
                $display("MISMATCH t=%0t  dut y=%h z=%b c=%b n=%b v=%b | exp y=%h z=%b c=%b n=%b v=%b",
                         $time, y, fz, fc, fn, fv, m_y, m_z, m_c, m_n, m_v);
        end
    end

`ifdef RTL_CHECKS
`ifndef NO_CLOCK_GATING
    integer gclk_edges = 0, en_edges = 0;
    always @(posedge dut.gclk) gclk_edges = gclk_edges + 1;
    always @(posedge clk)      if (en) en_edges = en_edges + 1;
`endif
`endif

    // enable glitch injector: toggles en while clk is high (ICG latch is opaque)
    reg glitch_en = 1'b0;
    always @(posedge clk) if (glitch_en) begin #GLT; en = ~en; end

    task drive;
        input        e;
        input [15:0] aa;
        input [15:0] bb;
        input [3:0]  oo;
        begin
            @(negedge clk);
            en = e;  a = aa;  b = bb;  op = oo;
        end
    endtask

    function [15:0] rnd_val;            // random operand biased to corner values
        input dummy;
        reg [31:0] t;
        begin
            t = $random;
            case (t[3:0])
                4'd0:    rnd_val = 16'h0000;
                4'd1:    rnd_val = 16'hFFFF;
                4'd2:    rnd_val = 16'h8000;
                4'd3:    rnd_val = 16'h7FFF;
                4'd4:    rnd_val = 16'h0001;
                default: rnd_val = t[31:16];
            endcase
        end
    endfunction

    reg [15:0] vals [0:13];
    integer i, j, o, nrand;

    initial begin
        if ($test$plusargs("VCD")) begin $dumpfile("tb_alu16.vcd"); $dumpvars(0, tb_alu16); end
        if (!$value$plusargs("NRAND=%d", nrand)) nrand = 20000;
        for (k = 0; k < 16; k = k + 1) cov_op[k] = 0;
        for (k = 0; k < 64; k = k + 1) begin cov1[k] = 0; cov0[k] = 0; end
        vals[0]  = 16'h0000; vals[1]  = 16'h0001; vals[2]  = 16'h0002; vals[3]  = 16'h0004;
        vals[4]  = 16'h0008; vals[5]  = 16'h000F; vals[6]  = 16'h0010; vals[7]  = 16'h00FF;
        vals[8]  = 16'hFF00; vals[9]  = 16'h5555; vals[10] = 16'hAAAA; vals[11] = 16'h7FFF;
        vals[12] = 16'h8000; vals[13] = 16'hFFFF;

        // 1. reset (async, held, enable low and high)
        #1; rst_n = 1'b0;
        drive(1'b0, 16'h1234, 16'h5678, 4'd0);
        drive(1'b0, 16'h1234, 16'h5678, 4'd0);
        drive(1'b1, 16'hFFFF, 16'hFFFF, 4'd1);
        drive(1'b1, 16'hFFFF, 16'hFFFF, 4'd1);
        @(negedge clk); rst_n = 1'b1;

        // 2. directed: all ops x all corner operand pairs
        for (o = 0; o < 16; o = o + 1)
            for (i = 0; i < 14; i = i + 1)
                for (j = 0; j < 14; j = j + 1)
                    drive(1'b1, vals[i], vals[j], o[3:0]);

        // 3. clock-gating hold test: enable low while inputs keep changing
        drive(1'b1, 16'h0F0F, 16'h00FF, 4'd0);
        drive(1'b1, 16'h0F0F, 16'h00FF, 4'd0);
        for (i = 0; i < 12; i = i + 1) drive(1'b0, $random, $random, $random);
        drive(1'b1, 16'h1111, 16'h2222, 4'd0);
        drive(1'b1, 16'h1111, 16'h2222, 4'd0);
        drive(1'b1, 16'h1111, 16'h2222, 4'd0);
        for (i = 0; i < 64; i = i + 1) drive(i[0], rnd_val(0), rnd_val(0), $random);

        // 4. enable glitches while clk is high (must not disturb the ICG)
        glitch_en = 1'b1;
        for (i = 0; i < 400; i = i + 1) drive($random, rnd_val(0), rnd_val(0), $random);
        glitch_en = 1'b0;
        drive(1'b1, 16'h0001, 16'h0001, 4'd0);

        // 5. constrained random (75 % enable duty)
        for (i = 0; i < nrand; i = i + 1)
            drive((({$random} % 4) != 0), rnd_val(0), rnd_val(0), $random);

        // 6. async reset pulses in the middle of operation
        drive(1'b1, 16'hABCD, 16'h1234, 4'd0);
        drive(1'b1, 16'hABCD, 16'h1234, 4'd0);
        @(posedge clk); #7  rst_n = 1'b0; #10 rst_n = 1'b1;     // pulse while clk high
        for (i = 0; i < 20; i = i + 1) drive(1'b1, rnd_val(0), rnd_val(0), $random);
        @(negedge clk);     #7  rst_n = 1'b0; #10 rst_n = 1'b1;     // pulse while clk low
        for (i = 0; i < 20; i = i + 1) drive(1'b1, rnd_val(0), rnd_val(0), $random);
        drive(1'b0, 16'h0, 16'h0, 4'd0);
        drive(1'b0, 16'h0, 16'h0, 4'd0);

        @(posedge clk); #(CHK + 10);

        $display("---- functional coverage (executed ops: count | flag bins seen as 0/1)");
        for (o = 0; o < 16; o = o + 1) begin
            $display("op %2d : %6d | z %s%s  c %s%s  n %s%s  v %s%s", o, cov_op[o],
                cov0[o*4+0] > 0 ? "0" : "-", cov1[o*4+0] > 0 ? "1" : "-",
                cov0[o*4+1] > 0 ? "0" : "-", cov1[o*4+1] > 0 ? "1" : "-",
                cov0[o*4+2] > 0 ? "0" : "-", cov1[o*4+2] > 0 ? "1" : "-",
                cov0[o*4+3] > 0 ? "0" : "-", cov1[o*4+3] > 0 ? "1" : "-");
            if (cov_op[o] == 0) begin
                errors = errors + 1;
                $display("COVERAGE HOLE: opcode %0d never executed", o);
            end
        end
`ifdef RTL_CHECKS
`ifndef NO_CLOCK_GATING
        $display("clock gating: enabled clk edges = %0d, gclk edges = %0d", en_edges, gclk_edges);
        if (en_edges != gclk_edges) begin
            errors = errors + 1;
            $display("CLOCK GATING ERROR: gclk edge count differs from enabled clk edge count");
        end
`endif
`endif
        if (errors == 0) $display("TB_PASS : %0d cycles checked, 0 errors", checks);
        else             $display("TB_FAIL : %0d errors in %0d cycles", errors, checks);
        $finish;
    end
endmodule
