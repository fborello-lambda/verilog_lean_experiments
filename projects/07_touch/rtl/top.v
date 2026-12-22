`default_nettype none
// Touch and proximity on pin 25. LEDs show how near the finger is; in toggle mode (`t`)
// each touch switches all of them on or off. S1 or `z` recalibrates: keep your hand away.
// `+` and `-` change the sensitivity. Packets of kind 7: index 0 = count, 1 = baseline,
// flags = LEDs lit in the low three bits, sensitivity in the high four.
module top #(parameter DIV = 234, parameter WINDOW = 2_700_000) (
    input  wire       clk,
    input  wire       btn_rst_n,
    input  wire       uart_rx,
    output wire       uart_tx,
    inout  wire       pad,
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

    wire        done;
    wire [19:0] count;
    capsense #(.WINDOW(WINDOW)) u_cap (
        .clk(clk), .rst(rst), .pad(pad), .done(done), .count(count));

    reg [19:0] baseline = 0;
    reg [3:0]  sens = 6;
    reg [1:0]  settle = 0;       // skip the first windows after a reset
    reg        toggle = 0, lamp = 0, touched = 0;
    wire [2:0] lit;
    level u_level (.baseline(baseline), .count(count), .sens(sens), .lit(lit));

    reg [2:0]  shown = 0;
    // The baseline follows slow drift, only while nothing is near.
    wire [19:0] diff = count > baseline ? count - baseline : baseline - count;
    wire [19:0] nudge = diff >> 4 != 0 ? diff >> 4 : diff != 0;

    always @(posedge clk) begin
        if (rst || (cmd_valid && cmd == "z")) begin
            settle <= 0; shown <= 0; lamp <= 0; touched <= 0; baseline <= 0;
        end else if (done) begin
            if (settle != 3) begin
                settle <= settle + 1'b1;
                baseline <= count;
            end else begin
                shown <= lit;
                if (lit == 0)
                    baseline <= count > baseline ? baseline + nudge : baseline - nudge;
                if (!touched && lit >= 4) begin touched <= 1'b1; lamp <= !lamp; end
                if (touched && lit <= 1) touched <= 1'b0;
            end
        end
        if (!toggle) lamp <= 1'b0;  // toggle mode always starts dark
        if (rst) begin
            sens <= 6; toggle <= 0;
        end else if (cmd_valid) begin
            if (cmd == "+" && sens != 11) sens <= sens + 1'b1;
            if (cmd == "-" && sens != 3) sens <= sens - 1'b1;
            if (cmd == "t") toggle <= !toggle;
        end
    end

    reg [1:0] part = 2;
    wire      sending;
    wire      send = part != 2 && !sending;
    always @(posedge clk) begin
        if (rst) part <= 2;
        else if (done) part <= 0;
        else if (send) part <= part + 1'b1;
    end
    packet #(.DIV(DIV)) u_packet (
        .clk(clk), .rst(rst), .send(send), .kind(8'd7), .index({6'd0, part}),
        .flags({sens, 1'b0, shown}), .value({4'd0, part[0] ? baseline : count}),
        .busy(sending), .tx(uart_tx));

    wire [5:0] bar = (6'd1 << shown) - 6'd1;
    assign led_n = ~(toggle ? {6{lamp}} : bar);
endmodule
