`default_nettype none
`timescale 1ns/1ps
// Decodes the serial line and compares each frame with the Lean model.
module tb;
    localparam DIV = 4;
    localparam FRAMES = 64 * 11;

    reg clk = 0;
    reg btn_rst_n = 1;
    wire [5:0] led_n;
    wire uart_tx;
    reg [9:0] expected [0:FRAMES-1];
    reg [9:0] got;
    integer i, b;

    top #(.PERIOD(600), .DIV(DIV)) dut (
        .clk(clk), .btn_rst_n(btn_rst_n), .led_n(led_n), .uart_tx(uart_tx));

    always #5 clk = !clk;

    initial if ($test$plusargs("vcd")) begin
        $dumpfile("build/tb.vcd");
        $dumpvars(0, tb);
    end

    initial begin
        $readmemh("build/expected.hex", expected);
        for (i = 0; i < FRAMES; i = i + 1) begin
            @(negedge uart_tx);
            repeat (DIV / 2) @(negedge clk);
            for (b = 0; b < 10; b = b + 1) begin
                got[b] = uart_tx;
                if (b < 9) repeat (DIV) @(negedge clk);
            end
            if (got !== expected[i]) begin
                $display("FAIL frame %0d: got %h, expected %h", i, got, expected[i]);
                $fatal(1);
            end
        end
        $display("PASS: %0d frames match the Lean model", FRAMES);
        $finish;
    end

    initial begin
        #500000 $display("FAIL: timeout");
        $fatal(1);
    end
endmodule
