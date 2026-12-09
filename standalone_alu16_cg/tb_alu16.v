`timescale 1ns/1ps
module tb_alu16;
    reg         clk   = 1'b0;
    reg         rst_n = 1'b1;
    reg         en    = 1'b1;
    reg  [15:0] a     = 16'd0;
    reg  [15:0] b     = 16'd0;
    reg  [2:0]  op    = 3'd0;

    wire [15:0] y;
    wire        carry;
    wire        zero;

    alu16 dut (
        .clk   (clk),
        .rst_n (rst_n),
        .en    (en),
        .a     (a),
        .b     (b),
        .op    (op),
        .y     (y),
        .carry (carry),
        .zero  (zero)
    );

`ifdef USE_SDF
    initial begin
        $sdf_annotate("alu16.sdf", dut);
    end
`endif

`ifndef GLS
    wire gclk;
    wire gate_en;
    assign gclk = dut.gclk;
`ifdef NO_GATING
    assign gate_en = en;
`elsif USE_SKY130_ICG
    assign gate_en = en;
`else
    assign gate_en = dut.en_latch;
`endif
`endif

    // 100 MHz clock (10 ns period)
    always #5 clk = ~clk;

    integer errors = 0;
    integer ccount = 0;
    integer i;
    reg [17:0] s;

    always @(posedge clk) ccount = ccount + 1;

`ifndef GLS
    integer gcount = 0;
    always @(posedge gclk) gcount = gcount + 1;
`endif

    // expected result {carry, y}
    function [16:0] model;
        input [2:0]  o;
        input [15:0] x;
        input [15:0] w;
        reg   [16:0] tmp;
        begin
            case (o)
                3'd0: begin tmp = {1'b0, x} + {1'b0, w}; model = tmp; end
                3'd1: model = {(x < w), x - w};
                3'd2: model = {1'b0, x & w};
                3'd3: model = {1'b0, x | w};
                3'd4: model = {1'b0, x ^ w};
                3'd5: model = {1'b0, ~x};
                3'd6: model = {x[15], x[14:0], 1'b0};
                3'd7: model = {x[0], 1'b0, x[15:1]};
                default: model = 17'd0;
            endcase
        end
    endfunction

    task apply;
        input [2:0]  o;
        input [15:0] x;
        input [15:0] w;
        reg   [16:0] e;
        begin
            @(negedge clk);
            en = 1'b1; op = o; a = x; b = w;
            @(posedge clk); #2;
            e = model(o, x, w);
            if ({carry, y, zero} === {e[16], e[15:0], (e[15:0] == 16'd0)})
                $display("PASS  op=%0d a=%h b=%h -> y=%h carry=%b zero=%b", o, x, w, y, carry, zero);
            else begin
                errors = errors + 1;
                $display("FAIL  op=%0d a=%h b=%h -> y=%h carry=%b zero=%b (expected y=%h carry=%b)",
                         o, x, w, y, carry, zero, e[15:0], e[16]);
            end
        end
    endtask

    initial begin
        $dumpfile("alu16.vcd");
        $dumpvars(0, tb_alu16);

        // async reset
        #1 rst_n = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        ccount = 0;
`ifndef GLS
        gcount = 0;
`endif

        // 1) all 8 operations
        apply(3'd0, 16'h1234, 16'h1111);   // ADD
        apply(3'd0, 16'hFFFF, 16'h0001);   // ADD with carry, result zero
        apply(3'd1, 16'h5000, 16'h2000);   // SUB
        apply(3'd1, 16'h0001, 16'h0002);   // SUB with borrow
        apply(3'd2, 16'hF0F0, 16'h0FF0);   // AND
        apply(3'd3, 16'hF0F0, 16'h0F0F);   // OR
        apply(3'd4, 16'hAAAA, 16'hFFFF);   // XOR
        apply(3'd5, 16'h00FF, 16'h0000);   // NOT
        apply(3'd6, 16'h8001, 16'h0000);   // SHL
        apply(3'd7, 16'h0003, 16'h0000);   // SHR

        // 2) clock gating: en=0, inputs keep changing, result must HOLD
        $display("--- clock gating test: en=0, outputs must hold");
        s = {carry, y, zero};
        for (i = 0; i < 4; i = i + 1) begin
            @(negedge clk);
            en = 1'b0; a = $random; b = $random; op = $random;
            @(posedge clk); #2;
            if ({carry, y, zero} !== s) begin
                errors = errors + 1;
                $display("FAIL  output changed while en=0");
            end else
                $display("PASS  output held while en=0 (y=%h)", y);
        end

        // 3) enable again
        apply(3'd0, 16'h0100, 16'h0200);
        apply(3'd4, 16'h1234, 16'h1234);
        @(negedge clk);

`ifndef GLS
        $display("--- clock activity: %0d clock cycles, %0d reached registers (%0d blocked pulses)",
                 ccount, gcount, ccount - gcount);
`endif
        if (errors == 0) $display("RESULT: ALL TESTS PASSED");
        else             $display("RESULT: %0d TESTS FAILED", errors);
        $finish;
    end
endmodule
