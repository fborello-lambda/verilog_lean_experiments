`default_nettype none
`timescale 1ns/1ps
// Compares the LEDs against the sequence produced by the Lean model.
module tb;
    reg clk = 0;
    reg btn_rst_n = 1;
    wire [5:0] led_n;
    reg [5:0] expected [0:127];
    reg [5:0] seen;
    integer i;

    top #(.PERIOD(4)) dut (.clk(clk), .btn_rst_n(btn_rst_n), .led_n(led_n));

    always #5 clk = !clk;

    initial if ($test$plusargs("vcd")) begin
        $dumpfile("build/tb.vcd");
        $dumpvars(0, tb);
    end

    initial begin
        $readmemh("build/expected.hex", expected);
        // The synchronizer starts low, so the design begins in reset.
        seen = 6'd0;
        for (i = 1; i < 128; i = i + 1) begin
            while (~led_n === seen) @(negedge clk);
            seen = ~led_n;
            if (seen !== expected[i]) begin
                $display("FAIL step %0d: got %h, expected %h", i, seen, expected[i]);
                $fatal(1);
            end
        end
        $display("PASS: 127 steps match the Lean model");
        $finish;
    end

    initial begin
        #100000 $display("FAIL: timeout");
        $fatal(1);
    end
endmodule
