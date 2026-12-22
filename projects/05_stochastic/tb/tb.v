`timescale 1ns/1ns
`default_nettype none
// The core against the Lean model for whole periods, then one run over the serial port.
module tb;
    reg clk = 0;
    always #5 clk = ~clk;

    reg rst = 1, go = 0, correlated = 0, hold = 0;
    reg [7:0] a = 0, b = 0;
    wire busy, report;
    wire [4:0] index;
    wire [16:0] ones;
    stoch dut (.clk(clk), .rst(rst), .go(go), .a(a), .b(b), .correlated(correlated),
               .hold(hold), .busy(busy), .report(report), .index(index), .ones(ones));
    always @(posedge clk) hold <= ($random % 8) == 0;

    localparam DIV = 8;
    reg rx = 1, trst_n = 1;
    wire tx;
    wire [5:0] led_n;
    top #(.DIV(DIV)) chip (
        .clk(clk), .btn_rst_n(trst_n), .uart_rx(rx), .uart_tx(tx), .led_n(led_n));

    reg [47:0] vec [0:103];  // a, b, c, index, count
    integer i, k, got = 0;

    task send(input [7:0] c);
        begin
            rx = 0; repeat (DIV) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin rx = c[k]; repeat (DIV) @(posedge clk); end
            rx = 1; repeat (2 * DIV) @(posedge clk);
        end
    endtask

    reg [7:0] pkt [0:7];
    reg [7:0] byte_in;
    integer n = 0, m, packets = 0, final_count = -1;
    initial forever begin
        @(negedge tx);
        repeat (DIV + DIV / 2) @(posedge clk);
        for (m = 0; m < 8; m = m + 1) begin byte_in[m] = tx; repeat (DIV) @(posedge clk); end
        pkt[n] = byte_in;
        n = n + 1;
        if (n == 8) begin
            n = 0;
            packets = packets + 1;
            if (pkt[1] == 5 && pkt[2] == 16) final_count = {pkt[4], pkt[5], pkt[6]};
        end
    end

    initial begin
        if ($test$plusargs("vcd")) begin $dumpfile("tb.vcd"); $dumpvars(0, tb); end
        $readmemh("expected.hex", vec);
        repeat (3) @(posedge clk);
        @(negedge clk) rst = 0;
        for (i = 0; i < 104; i = i + 1) begin
            if (i % 13 == 0) begin
                wait (!busy);
                @(negedge clk);
                a = vec[i][47:40]; b = vec[i][39:32]; correlated = vec[i][28]; go = 1;
                @(negedge clk) go = 0;
            end
            @(posedge report);
            @(negedge clk);
            if (index !== vec[i][27:20] || ones !== vec[i][19:0]) begin
                $display("FAIL case %0d: index %0d count %0d, model %0d %0d",
                         i, index, ones, vec[i][27:20], vec[i][19:0]);
                $fatal(1);
            end
        end
        // Exact over a full period: a * b, less the missing zero state.
        if (ones !== 200 * 100 - 1) begin $display("FAIL: not a*b-1"); $fatal(1); end
        send("A"); send(8'd200); send("B"); send(8'd50); send("g");
        wait (packets == 13);
        if (final_count !== 200 * 50 - 1) begin
            $display("FAIL: serial run gave %0d", final_count); $fatal(1);
        end
        $display("PASS: 104 counts match the Lean model; serial run exact");
        $finish;
    end
    initial begin #60_000_000; $display("FAIL: timeout"); $fatal(1); end
endmodule
