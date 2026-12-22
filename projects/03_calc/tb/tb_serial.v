`default_nettype none
`timescale 1ns/1ps
// The whole design through its serial pins: baud error, noise and broken bytes.
module tb_serial;
    localparam DIV = 32;
    localparam BIT = DIV * 10;          // ns, with a 10 ns clock

    reg clk = 0;
    reg btn_rst_n = 1;
    reg rx = 1;
    wire tx;
    wire [5:0] led_n;

    top #(.DIV(DIV)) dut (
        .clk(clk), .btn_rst_n(btn_rst_n), .uart_rx(rx), .uart_tx(tx), .led_n(led_n));

    always #5 clk = !clk;

    reg [63:0] got = 0;                 // last bytes received, newest in the low byte
    integer count = 0, k;
    reg [7:0] c;
    always begin
        @(negedge tx);
        #(BIT / 2);
        for (k = 0; k < 8; k = k + 1) begin #(BIT); c[k] = tx; end
        #(BIT);
        got = {got[55:0], c};
        count = count + 1;
    end

    task send(input [7:0] value, input integer bit_ns, input stop);
        integer i;
        begin
            rx = 0; #(bit_ns);
            for (i = 0; i < 8; i = i + 1) begin rx = value[i]; #(bit_ns); end
            rx = stop; #(bit_ns);
            rx = 1;
        end
    endtask

    task line(input [63:0] text, input integer bit_ns);    // packed string, then LF
        integer i;
        begin
            for (i = 7; i >= 0; i = i - 1)
                if (text[i*8 +: 8] != 0) send(text[i*8 +: 8], bit_ns, 1'b1);
            send(8'h0a, bit_ns, 1'b1);
        end
    endtask

    task expect_reply(input [63:0] text, input integer length);    // without CR LF
        begin
            #(BIT * 100);
            if (count != length + 2 ||
                (got & ~(~64'd0 << (8 * (length + 2)))) != {text, 16'h0d0a}) begin
                $display("FAIL: expected %0s, got %0d bytes %h", text, count, got);
                $fatal(1);
            end
            count = 0;
        end
    endtask

    initial begin
        #(BIT * 4);
        line("2+2", BIT);                  expect_reply("4", 1);
        line("99*99", BIT * 97 / 100);     expect_reply("9801", 4);   // host 3% fast
        line("0-99", BIT * 103 / 100);     expect_reply("-99", 3);    // host 3% slow
        line("100+1", BIT);                expect_reply("ERR", 3);
        rx = 0; #(BIT / 4); rx = 1; #(BIT * 2);                       // a glitch is ignored
        line("7*6", BIT);                  expect_reply("42", 2);
        send("1", BIT, 1'b1); send("+", BIT, 1'b1);
        send("5", BIT, 1'b0); #(BIT * 2);                             // bad stop bit
        line("1", BIT);                    expect_reply("ERR", 3);
        rx = 0; #(BIT * 30); rx = 1; #(BIT * 2);                      // break
        line("", BIT);                     expect_reply("ERR", 3);
        line("8-3", BIT);                  expect_reply("5", 1);
        $display("PASS: serial cases");
        $finish;
    end

    initial begin
        #2000000 $display("FAIL: timeout");
        $fatal(1);
    end
endmodule
