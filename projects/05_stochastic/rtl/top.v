`default_nettype none
// Stochastic computing on the serial port. Commands:
//   A<byte>  set the first input        B<byte>  set the second input
//   c        streams share one random byte (on or off)
//   g        run and report: packets of kind 5, index = length, flags = correlated
module top #(parameter DIV = 234) (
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

    reg [7:0] a = 128, b = 128;
    reg [1:0] expect_byte = 0;   // 1: next byte is a, 2: next byte is b
    reg       correlated = 0;
    wire      go = cmd_valid && expect_byte == 0 && cmd == "g";
    always @(posedge clk) begin
        if (rst) begin
            a <= 128; b <= 128; expect_byte <= 0; correlated <= 0;
        end else if (cmd_err) begin
            expect_byte <= 0;
        end else if (cmd_valid) begin
            expect_byte <= 0;
            if (expect_byte == 1) a <= cmd;
            else if (expect_byte == 2) b <= cmd;
            else if (cmd == "A") expect_byte <= 1;
            else if (cmd == "B") expect_byte <= 2;
            else if (cmd == "c") correlated <= !correlated;
        end
    end

    wire        busy, report, sending;
    wire [4:0]  index;
    wire [16:0] ones;
    stoch u_stoch (
        .clk(clk), .rst(rst), .go(go), .a(a), .b(b), .correlated(correlated),
        .hold(sending), .busy(busy), .report(report), .index(index), .ones(ones));

    packet #(.DIV(DIV)) u_packet (
        .clk(clk), .rst(rst), .send(report), .kind(8'd5), .index({3'd0, index}),
        .flags({7'd0, correlated}), .value({7'd0, ones}), .busy(sending), .tx(uart_tx));

    assign led_n = ~{correlated, busy, a[7:6], b[7:6]};
endmodule
