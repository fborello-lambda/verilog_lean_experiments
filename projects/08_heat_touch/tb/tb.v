`timescale 1ns/100ps
`default_nettype none
// Stand-in rings whose period grows with `warmth`, as a stand-in for temperature.
module ro_array (input wire [15:0] en, output reg [15:0] out);
    real warmth = 1.0;
    initial out = 16'hffff;
    genvar i;
    generate for (i = 0; i < 16; i = i + 1) begin : g
        always begin
            wait (en[i]);
            while (en[i]) #((9 + i) * warmth) out[i] = ~out[i];
            out[i] = 1'b1;
        end
    end endgenerate
endmodule

// The filter against the Lean model, then the whole button.
module tb;
    reg clk = 0;
    always #18 clk = ~clk;

    reg load = 0, en = 0;
    reg [19:0] x = 0;
    wire [19:0] y;
    ema #(.K(3)) dut (.clk(clk), .load(load), .en(en), .x(x), .y(y));

    localparam DIV = 8;
    reg rx = 1, trst_n = 1;
    wire tx;
    wire [5:0] led_n;
    top #(.DIV(DIV), .WINDOW(1000), .SETTLE(32), .CAL(20), .SENS(6), .FAST_K(1), .BASE_K(9))
        chip (.clk(clk), .btn_rst_n(trst_n), .uart_rx(rx), .uart_tx(tx), .led_n(led_n));

    reg [39:0] vec [0:2999];
    integer i, k;
    task readings(input integer n);
        begin repeat (n) @(posedge chip.fresh); repeat (5) @(posedge clk); end
    endtask
    task send(input [7:0] c);
        begin
            rx = 0; repeat (DIV) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin rx = c[k]; repeat (DIV) @(posedge clk); end
            rx = 1; repeat (2 * DIV) @(posedge clk);
        end
    endtask
    task expect_leds(input [5:0] want, input [8*16-1:0] what);
        begin
            if (~led_n !== want || ^chip.rest === 1'bx) begin
                $display("FAIL %0s: leds %b, recent %0d rest %0d", what, ~led_n,
                         chip.recent, chip.rest);
                $fatal(1);
            end
        end
    endtask
    task touch(input real w);
        begin chip.u_ro.warmth = w; readings(10); chip.u_ro.warmth = 1.0; readings(10); end
    endtask

    initial begin
        if ($test$plusargs("vcd")) begin $dumpfile("tb.vcd"); $dumpvars(0, tb); end
        $readmemh("expected.hex", vec);
        @(negedge clk) x = 20'd500000; load = 1;
        @(negedge clk) load = 0; en = 1;
        for (i = 0; i < 3000; i = i + 1) begin
            x = vec[i][39:20];
            @(negedge clk);
            if (y !== vec[i][19:0]) begin
                $display("FAIL vector %0d: %0d, model %0d", i, y, vec[i][19:0]); $fatal(1);
            end
        end
        en = 0;

        readings(30);
        expect_leds(6'b000000, "at rest");
        chip.u_ro.warmth = 1.2; readings(10);
        expect_leds(6'b111111, "warmer");
        chip.u_ro.warmth = 1.0; readings(10);
        expect_leds(6'b000000, "lifted");
        chip.u_ro.warmth = 0.85; readings(10);
        expect_leds(6'b111111, "cooler");
        chip.u_ro.warmth = 1.0; readings(10);
        send("t");
        touch(1.2);
        expect_leds(6'b111111, "toggled on");
        touch(1.2);
        expect_leds(6'b000000, "toggled off");
        $display("PASS: 3000 filter updates match the Lean model; heat button works");
        $finish;
    end
    initial begin #200_000_000; $display("FAIL: timeout"); $fatal(1); end
endmodule
