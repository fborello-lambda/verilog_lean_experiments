`default_nettype none
// Ring-oscillator lab. One-byte commands from the laptop:
//   S       scan all 16 rings (power-on default)
//   0-9 a-f measure one ring repeatedly with a short window
//   T       stream random bytes from the jitter of all rings
//   H / J   heater bank A / B on,  h  both off   (S2 held: both on)
// Every answer is a packet, see packet.v.
module top #(
    parameter DIV          = 234,
    parameter SCAN_WINDOW  = 270_000,      // 10 ms
    parameter FAST_WINDOW  = 27_000,       // 1 ms
    parameter SAMPLE       = 270,          // clk cycles between raw TRNG samples
    parameter SETTLE       = 256,
    parameter HEAT_LIMIT   = 1_620_000_000
) (
    input  wire       clk,
    input  wire       btn_rst_n,
    input  wire       btn_heat_n,
    input  wire       uart_rx,
    output wire       uart_tx,
    output wire [5:0] led_n
);
    localparam SCAN = 2'd0, FAST = 2'd1, TRNG = 2'd2;

    wire rst_n, heat_btn_n;
    sync2 u_rst (.clk(clk), .d(btn_rst_n), .q(rst_n));
    sync2 u_btn (.clk(clk), .d(btn_heat_n), .q(heat_btn_n));
    // The synchronizers start at 0, so hold reset until they show the pins.
    reg [3:0] por = 0;
    always @(posedge clk) if (!por[3]) por <= por + 1'b1;
    wire rst = !por[3] || !rst_n;

    wire [7:0] cmd;
    wire       cmd_valid, cmd_err;
    uart_rx #(.DIV(DIV)) u_rx (
        .clk(clk), .rst(rst), .rx(uart_rx), .data(cmd), .valid(cmd_valid), .err(cmd_err));

    wire is_digit = cmd >= "0" && cmd <= "9";
    wire is_hex   = cmd >= "a" && cmd <= "f";
    reg [1:0] mode = SCAN;
    reg [3:0] chosen = 0;
    always @(posedge clk) begin
        if (rst) mode <= SCAN;
        else if (cmd_valid) begin
            if (cmd == "S") mode <= SCAN;
            if (cmd == "T") mode <= TRNG;
            if (is_digit) begin mode <= FAST; chosen <= cmd[3:0]; end
            if (is_hex)   begin mode <= FAST; chosen <= cmd[3:0] + 4'd9; end
        end
    end

    wire [1:0] heat;
    heater_ctl #(.LIMIT(HEAT_LIMIT)) u_heat (
        .clk(clk), .rst(rst),
        .on_a(cmd_valid && cmd == "H"), .on_b(cmd_valid && cmd == "J"),
        .off(cmd_valid && cmd == "h"),
        .button(por[3] && !heat_btn_n), .heat(heat));
    heaters u_banks (.clk(clk), .heat(heat));

    wire [15:0] ro, en_measure;
    ro_array u_ro (.en(mode == TRNG ? 16'hffff : en_measure), .out(ro));

    // Counting modes: measure, send, move on.
    reg        start = 1'b0;
    reg [3:0]  ring = 0;
    reg [1:0]  job_mode = SCAN;
    wire       busy, done, sending;
    wire [23:0] count;
    measure #(.SETTLE(SETTLE)) u_measure (
        .clk(clk), .rst(rst), .start(start), .ring(ring),
        .window(job_mode == FAST ? FAST_WINDOW[23:0] : SCAN_WINDOW[23:0]),
        .ro(ro), .en(en_measure), .busy(busy), .done(done), .count(count));

    reg [3:0] next_scan = 0;
    always @(posedge clk) begin
        start <= 1'b0;
        if (rst) next_scan <= 0;
        else if (!busy && !start && !done && !sending && mode != TRNG) begin
            start <= 1'b1;
            job_mode <= mode;
            ring <= (mode == FAST) ? chosen : next_scan;
            if (mode == SCAN) next_scan <= next_scan + 1'b1;
        end
    end

    // Random bytes: XOR of every ring, sampled by the crystal clock, 8 samples XORed per bit.
    wire raw;
    sync2 u_raw (.clk(clk), .d(^ro), .q(raw));
    reg [$clog2(SAMPLE)-1:0] tick = 0;
    reg [2:0]  fold = 0;
    reg        acc = 0;
    reg [4:0]  nbits = 0;
    reg [23:0] random = 0;
    reg        random_ready = 0;
    reg [7:0]  seq = 0;
    always @(posedge clk) begin
        random_ready <= 1'b0;
        if (mode != TRNG || rst) begin
            tick <= 0; fold <= 0; acc <= 0; nbits <= 0;
        end else if (tick != SAMPLE - 1) begin
            tick <= tick + 1'b1;
        end else begin
            tick <= 0;
            fold <= fold + 1'b1;
            acc  <= (fold == 7) ? 1'b0 : acc ^ raw;
            if (fold == 7) begin
                random <= {random[22:0], acc ^ raw};
                if (nbits == 23) begin nbits <= 0; random_ready <= 1'b1; end
                else nbits <= nbits + 1'b1;
            end
        end
        if (random_ready) seq <= seq + 1'b1;
    end

    // A count finished after switching to T ran with every ring on, so it is dropped.
    wire send = (done && mode != TRNG) || random_ready;
    packet #(.DIV(DIV)) u_packet (
        .clk(clk), .rst(rst), .send(send),
        .kind(done ? (job_mode == FAST ? 8'd2 : 8'd1) : 8'd3),
        .index(done ? {4'd0, ring} : seq),
        .flags({6'd0, heat}),
        .value(done ? count : random),
        .busy(sending), .tx(uart_tx));

    assign led_n = ~{heat, mode == TRNG, mode == FAST, mode == SCAN, sending};
endmodule
