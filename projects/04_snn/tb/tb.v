`timescale 1ns/1ns
`default_nettype none
// The network core against 600 ticks of the Lean model, then the serial commands.
module tb;
    reg clk = 0;
    always #5 clk = ~clk;

    reg rst = 1, tick = 0, inhibit = 1;
    reg [63:0] stim = 0;
    wire busy, done;
    wire [63:0] fired;
    snn dut (.clk(clk), .rst(rst), .tick(tick), .stim(stim), .inhibit(inhibit),
             .busy(busy), .done(done), .fired(fired));

    localparam DIV = 8;
    reg rx = 1, trst_n = 1;
    wire tx;
    wire [5:0] led_n;
    top #(.DIV(DIV), .TICK(4000)) chip (
        .clk(clk), .btn_rst_n(trst_n), .uart_rx(rx), .uart_tx(tx), .led_n(led_n));

    reg [131:0] vec [0:599];
    integer i, k, spikes = 0;

    task send(input [7:0] c);
        begin
            rx = 0; repeat (DIV) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin rx = c[k]; repeat (DIV) @(posedge clk); end
            rx = 1; repeat (2 * DIV) @(posedge clk);
        end
    endtask

    // Collect the spike words the chip sends.
    reg [7:0] pkt [0:7];
    reg [7:0] b;
    reg [63:0] word = 0;
    integer n = 0, m, words = 0;
    reg seen20 = 0, seen21 = 0, seen23 = 0;
    initial forever begin
        @(negedge tx);
        repeat (DIV + DIV / 2) @(posedge clk);
        for (m = 0; m < 8; m = m + 1) begin b[m] = tx; repeat (DIV) @(posedge clk); end
        pkt[n] = b;
        n = n + 1;
        if (n == 8) begin
            n = 0;
            if (pkt[0] != 8'hA5 || pkt[1] != 4) begin $display("FAIL: bad packet"); $fatal(1); end
            if (pkt[2] == 0) word[23:0] = {pkt[4], pkt[5], pkt[6]};
            if (pkt[2] == 1) word[47:24] = {pkt[4], pkt[5], pkt[6]};
            if (pkt[2] == 2) begin
                word[63:48] = {pkt[5], pkt[6]};
                words = words + 1;
                if (word[20]) seen20 = 1;
                if (word[21]) seen21 = 1;
                if (word[23]) seen23 = 1;
            end
        end
    end

    initial begin
        if ($test$plusargs("vcd")) begin $dumpfile("tb.vcd"); $dumpvars(0, tb); end
        $readmemh("expected.hex", vec);
        repeat (3) @(posedge clk);
        @(negedge clk) rst = 0;
        wait (!busy);
        for (i = 0; i < 600; i = i + 1) begin
            @(negedge clk);
            stim = vec[i][131:68]; inhibit = vec[i][64]; tick = 1;
            @(negedge clk) tick = 0; stim = 64'hx;
            wait (done);
            if (fired !== vec[i][63:0]) begin
                $display("FAIL tick %0d: fired %h, model %h", i, fired, vec[i][63:0]);
                $fatal(1);
            end
            for (k = 0; k < 64; k = k + 1) spikes = spikes + fired[k];
        end
        send("5");  // neuron 20
        repeat (40000) @(posedge clk);
        if (!(seen20 && seen21 && seen23)) begin $display("FAIL: no wave from the command"); $fatal(1); end
        $display("PASS: 600 ticks, %0d spikes match the Lean model; %0d words over serial",
                 spikes, words);
        $finish;
    end
    initial begin #20_000_000; $display("FAIL: timeout"); $fatal(1); end
endmodule
