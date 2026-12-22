`default_nettype none
`timescale 1ns/1ps
// Feeds calc.v every test line from the Lean model and compares the answers byte for byte.
module tb;
    reg clk = 0;
    reg rst = 1;
    reg [7:0] rx_data = 0;
    reg rx_valid = 0;
    wire [7:0] tx_data;
    wire tx_valid, busy;
    wire [5:0] shown;
    reg tx_ready = 0;

    calc dut (
        .clk(clk), .rst(rst), .rx_data(rx_data), .rx_valid(rx_valid), .rx_err(1'b0),
        .tx_data(tx_data), .tx_valid(tx_valid), .tx_ready(tx_ready), .busy(busy),
        .shown(shown));

    always #5 clk = !clk;
    always @(negedge clk) tx_ready <= !tx_ready;    // a transmitter that is not always ready

    integer stim, expected, byte_in, want, got_count = 0, lines = 0;

    always @(posedge clk) if (tx_valid && tx_ready) begin
        if ($fscanf(expected, "%h", want) != 1 || tx_data !== want[7:0]) begin
            $display("FAIL reply byte %0d (line %0d): got %h, expected %h",
                     got_count, lines, tx_data, want[7:0]);
            $fatal(1);
        end
        got_count = got_count + 1;
    end

    initial if ($test$plusargs("vcd")) begin
        $dumpfile("build/tb.vcd");
        $dumpvars(0, tb);
    end

    initial begin
        stim = $fopen("build/stim.hex", "r");
        expected = $fopen("build/expected.hex", "r");
        if (stim == 0 || expected == 0) $fatal(1, "missing vectors");
        repeat (2) @(negedge clk);
        rst = 0;
        while ($fscanf(stim, "%h", byte_in) == 1) begin
            @(negedge clk);
            rx_data = byte_in[7:0];
            rx_valid = 1;
            @(negedge clk);
            rx_valid = 0;
            if (byte_in == 8'h0a || byte_in == 8'h0d) lines = lines + 1;
            while (busy) @(negedge clk);
        end
        if ($fscanf(expected, "%h", want) == 1) $fatal(1, "FAIL: replies missing");
        $display("PASS: %0d line endings, %0d reply bytes match the Lean model", lines, got_count);
        $finish;
    end
endmodule
