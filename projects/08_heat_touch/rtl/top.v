`default_nettype none
// A button made of the chip itself: a finger on the package changes its temperature, which
// changes the speed of the ring oscillators. All 16 rings are timed in turn; their sum is
// compared with a slow average of itself. LEDs show how far it has moved.
//   t       toggle mode: each touch switches all LEDs on or off
//   + -     more or less sensitive
//   z, S1   recalibrate (keep your finger off)
// Packets of kind 8: index 0 = recent reading, 1 = resting value,
// flags = sensitivity in the high four bits, LEDs lit in the low three.
module top #(
    parameter DIV    = 234,
    parameter WINDOW = 27_000,  // 1 ms per ring, about 61 readings a second
    parameter SETTLE = 256,
    parameter CAL    = 120,     // readings taken as the resting value after a reset
    parameter SENS   = 12,
    parameter FAST_K = 3,       // about 0.1 s
    parameter BASE_K = 11       // about half a minute
) (
    input  wire       clk,
    input  wire       btn_rst_n,
    input  wire       uart_rx,
    output wire       uart_tx,
    output wire [5:0] led_n
);
    wire rst_n;
    sync2 u_rst (.clk(clk), .d(btn_rst_n), .q(rst_n));
    reg [3:0] por = 0;
    always @(posedge clk) if (!por[3]) por <= por + 1'b1;
    wire rst = !por[3] || !rst_n;

    wire [7:0] cmd;
    wire       cmd_valid, cmd_err;
    uart_rx #(.DIV(DIV)) u_rx (
        .clk(clk), .rst(rst), .rx(uart_rx), .data(cmd), .valid(cmd_valid), .err(cmd_err));

    wire [15:0] ro, en;
    ro_array u_ro (.en(en), .out(ro));

    reg         start = 1'b0;
    reg  [3:0]  ring = 0;
    wire        busy, done;
    wire [23:0] count;
    measure #(.SETTLE(SETTLE)) u_measure (
        .clk(clk), .rst(rst), .start(start), .ring(ring), .window(WINDOW[23:0]),
        .ro(ro), .en(en), .busy(busy), .done(done), .count(count));

    // One reading is the sum over all rings.
    reg [23:0] sum = 0;
    reg [19:0] sample = 0;
    reg        fresh = 1'b0;
    always @(posedge clk) begin
        start <= 1'b0;
        fresh <= 1'b0;
        if (rst) begin
            ring <= 0; sum <= 0;
        end else if (done) begin
            ring <= ring + 1'b1;
            if (ring == 15) begin
                sample <= (sum + count) >> 3; sum <= 0; fresh <= 1'b1;
            end else begin
                sum <= sum + count;
            end
        end else if (!busy && !start) begin
            start <= 1'b1;
        end
    end

    reg [7:0]  settled = 0;
    wire       calibrating = settled != CAL;
    wire       recal = rst || (cmd_valid && cmd == "z");
    reg        touched = 0, toggle = 0, lamp = 0;
    reg [2:0]  shown = 0;
    reg [2:0]  slow = 0;  // while touched, the resting value moves eight times more slowly

    wire [19:0] recent, rest;
    ema #(.K(FAST_K)) u_fast (
        .clk(clk), .load(fresh && calibrating), .en(fresh), .x(sample), .y(recent));
    ema #(.K(BASE_K)) u_base (
        .clk(clk), .load(fresh && calibrating), .en(fresh && (shown == 0 || slow == 0)),
        .x(sample), .y(rest));

    // A finger may warm or cool the die, so only the size of the move counts.
    wire [19:0] move = recent > rest ? recent - rest : rest - recent;
    wire [2:0]  lit;
    reg  [3:0]  sens = SENS;
    level u_level (
        .baseline(rest), .count(move > rest ? 20'd0 : rest - move), .sens(sens), .lit(lit));

    always @(posedge clk) begin
        if (recal) begin
            settled <= 0; shown <= 0; touched <= 0; lamp <= 0; slow <= 0;
        end else if (fresh) begin
            slow <= slow + 1'b1;
            if (calibrating) begin
                settled <= settled + 1'b1;
            end else begin
                shown <= lit;
                if (!touched && lit >= 3) begin touched <= 1'b1; lamp <= !lamp; end
                if (touched && lit <= 1) touched <= 1'b0;
            end
        end
        if (!toggle) lamp <= 1'b0;
        if (rst) begin
            sens <= SENS; toggle <= 0;
        end else if (cmd_valid) begin
            if (cmd == "+" && sens != 15) sens <= sens + 1'b1;
            if (cmd == "-" && sens != 6) sens <= sens - 1'b1;
            if (cmd == "t") toggle <= !toggle;
        end
    end

    reg [1:0] part = 2;
    wire      sending;
    wire      send = part != 2 && !sending;
    always @(posedge clk) begin
        if (rst) part <= 2;
        else if (fresh) part <= 0;
        else if (send) part <= part + 1'b1;
    end
    packet #(.DIV(DIV)) u_packet (
        .clk(clk), .rst(rst), .send(send), .kind(8'd8), .index({6'd0, part}),
        .flags({sens, 1'b0, shown}), .value({4'd0, part[0] ? rest : recent}),
        .busy(sending), .tx(uart_tx));

    // Blinking while calibrating, so it is clear when not to touch.
    wire [5:0] bar = (6'd1 << shown) - 6'd1;
    assign led_n = ~(calibrating ? {6{settled[3]}} : toggle ? {6{lamp}} : bar);
endmodule
