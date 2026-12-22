`timescale 1ns/1ns
`default_nettype none
// Drives the whole lab over its serial pins, with stand-in oscillators.
module tb;
    localparam DIV = 16, SCAN = 4000, FAST = 1000, HEAT_LIMIT = 60000;
    reg clk = 0, rx = 1, btn_rst_n = 1, btn_heat_n = 1;
    wire tx;
    wire [5:0] led_n;
    always #18 clk = ~clk;  // 36 ns, close to 27 MHz

    top #(.DIV(DIV), .SCAN_WINDOW(SCAN), .FAST_WINDOW(FAST), .SAMPLE(16), .SETTLE(32),
          .HEAT_LIMIT(HEAT_LIMIT)) dut (
        .clk(clk), .btn_rst_n(btn_rst_n), .btn_heat_n(btn_heat_n),
        .uart_rx(rx), .uart_tx(tx), .led_n(led_n));

    // Receive packets.
    reg [7:0] got [0:7];
    reg [7:0] b, kind, index, flags;
    reg [23:0] value;
    integer n = 0, packets = 0, i;
    initial forever begin
        @(negedge tx);
        repeat (DIV + DIV / 2) @(posedge clk);
        for (i = 0; i < 8; i = i + 1) begin b[i] = tx; repeat (DIV) @(posedge clk); end
        if (!tx) fail("bad stop bit");
        got[n] = b;
        if (n == 0 && b != 8'hA5) fail("no header");
        if (n == 7) begin
            if (b != ((got[1] + got[2] + got[3] + got[4] + got[5] + got[6]) & 8'hff))
                fail("bad checksum");
            kind = got[1]; index = got[2]; flags = got[3];
            value = {got[4], got[5], got[6]};
            packets = packets + 1;
            n = 0;
        end else n = n + 1;
    end

    task fail(input [511:0] why);
        begin $display("FAIL: %0s (packet %0d)", why, packets); $fatal(1); end
    endtask

    task send(input [7:0] c);
        integer k;
        begin
            rx = 0; repeat (DIV) @(posedge clk);
            for (k = 0; k < 8; k = k + 1) begin rx = c[k]; repeat (DIV) @(posedge clk); end
            rx = 1; repeat (2 * DIV) @(posedge clk);
        end
    endtask

    task next_packet;
        integer old;
        begin old = packets; wait (packets != old); end
    endtask

    task check_count(input integer window);
        integer want;
        begin
            want = window * 36 / (2 * (9 + index));
            if (value + 2 < want || value > want + 2) begin
                $display("ring %0d counted %0d, want %0d", index, value, want);
                fail("wrong count");
            end
        end
    endtask

    // Packet-format check against the Lean model, on a second, directly driven instance.
    reg p_send = 0, p_rst = 1;
    reg [7:0] p_kind, p_index, p_flags;
    reg [23:0] p_value;
    wire p_busy, p_tx;
    packet #(.DIV(2)) u_packet (.clk(clk), .rst(p_rst), .send(p_send), .kind(p_kind),
        .index(p_index), .flags(p_flags), .value(p_value), .busy(p_busy), .tx(p_tx));
    reg [111:0] vec [0:255];
    reg [63:0] frame;
    reg [7:0] pb;
    task check_vectors;
        integer v, k, j;
        begin
            $readmemh("packets.hex", vec);
            @(negedge clk) p_rst = 0;
            for (v = 0; v < 256; v = v + 1) begin
                @(negedge clk);
                {p_kind, p_index, p_flags, p_value} = vec[v][111:64];
                p_send = 1;
                @(negedge clk) p_send = 0;
                for (k = 0; k < 8; k = k + 1) begin
                    @(negedge p_tx);
                    repeat (3) @(posedge clk);
                    for (j = 0; j < 8; j = j + 1) begin pb[j] = p_tx; repeat (2) @(posedge clk); end
                    frame = {frame[55:0], pb};
                end
                if (frame !== vec[v][63:0]) fail("packet differs from the Lean model");
                wait (!p_busy);
            end
        end
    endtask

    integer k, start;
    reg [15:0] seen;
    initial begin
        if ($test$plusargs("vcd")) begin $dumpfile("tb.vcd"); $dumpvars(0, tb); end
        btn_rst_n = 0;  // keep the lab quiet while the packet sender is checked alone
        check_vectors;
        btn_rst_n = 1;

        // Power on: scanning, rings in order, counts matching each ring's period.
        for (k = 0; k < 18; k = k + 1) begin
            next_packet;
            if (kind != 1 || index != k % 16 || flags != 0) fail("bad scan packet");
            check_count(SCAN);
        end

        send("c");  // ring 12, fast
        next_packet; next_packet; next_packet;
        for (k = 0; k < 3; k = k + 1) begin
            next_packet;
            if (kind != 2 || index != 12) fail("bad fast packet");
            check_count(FAST);
        end

        send("H"); next_packet; next_packet;
        if (flags != 1) fail("heater A not reported");
        send("J"); next_packet; next_packet;
        if (flags != 3) fail("heater B not reported");
        send("h"); next_packet; next_packet;
        if (flags != 0) fail("heaters not off");

        // The heater switches itself off after HEAT_LIMIT cycles.
        send("H"); next_packet; next_packet;
        if (flags != 1) fail("heater A not reported again");
        repeat (HEAT_LIMIT) @(posedge clk);
        next_packet; next_packet;
        if (flags != 0) fail("heater time limit not applied");

        send("T"); next_packet; next_packet;
        start = index;
        for (k = 1; k <= 8; k = k + 1) begin
            next_packet;
            if (kind != 3 || index != ((start + k) & 255)) fail("bad random packet");
        end

        send("S"); next_packet; next_packet; next_packet;
        if (kind != 1) fail("did not return to scanning");

        $display("PASS: %0d lab packets and 256 Lean packets", packets);
        $finish;
    end

    initial begin #400_000_000; fail("timeout"); end
endmodule
