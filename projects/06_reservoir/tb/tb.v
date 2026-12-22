`timescale 1ns/1ns
`default_nettype none
// Protocol only: the analog behaviour of the loops exists on the chip, not in simulation.
module tb;
    reg clk = 0;
    always #20 clk = ~clk;

    localparam DIV = 8;
    reg rx = 1, trst_n = 1;
    wire tx;
    wire [5:0] led_n;
    top #(.DIV(DIV)) chip (
        .clk(clk), .btn_rst_n(trst_n), .uart_rx(rx), .uart_tx(tx), .led_n(led_n));

    integer k;
    task send(input [7:0] c);
        begin
            rx = 0; repeat (DIV) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin rx = c[k]; repeat (DIV) @(posedge clk); end
            rx = 1; repeat (2 * DIV) @(posedge clk);
        end
    endtask

    reg [7:0] pkt [0:7];
    reg [7:0] b;
    reg [15:0] lfsr = 16'hACE1;
    reg expect_u = 0;
    integer n = 0, m, packets = 0, ones = 0;
    initial forever begin
        @(negedge tx);
        repeat (DIV + DIV / 2) @(posedge clk);
        for (m = 0; m < 8; m = m + 1) begin b[m] = tx; repeat (DIV) @(posedge clk); end
        pkt[n] = b;
        n = n + 1;
        if (n == 8) begin
            n = 0;
            if (pkt[0] != 8'hA5 || pkt[1] != 6 || pkt[2] != packets % 2) begin
                $display("FAIL: packet %0d is wrong", packets); $fatal(1);
            end
            if (pkt[3][0] !== expect_u) begin
                $display("FAIL: input bit of packet %0d", packets); $fatal(1);
            end
            ones = ones + pkt[3][0];
            if (packets % 2 == 1) begin
                expect_u = lfsr[15];
                lfsr = {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
            end
            packets = packets + 1;
        end
    end

    integer i, fd;
    initial begin
        if ($test$plusargs("vcd")) begin $dumpfile("tb.vcd"); $dumpvars(0, tb); end
        repeat (20) @(posedge clk);
        send("g");
        wait (packets == 2048);
        repeat (50) @(posedge clk);
        if (chip.enable !== 0 || led_n[5] !== 1) begin $display("FAIL: not idle"); $fatal(1); end
        $display("PASS: 1024 steps sent, input bits as expected (%0d ones)", ones / 2);
        send("m");
        send("g");
        wait (packets == 4096);
        repeat (50) @(posedge clk);
        fd = $fopen("clocked.hex", "w");
        for (i = 0; i < 1024; i = i + 1) $fdisplay(fd, "%h", chip.mem[i]);
        $fclose(fd);
        $finish;
    end
    initial begin #200_000_000; $display("FAIL: timeout"); $fatal(1); end
endmodule
