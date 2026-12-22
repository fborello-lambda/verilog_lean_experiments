`default_nettype none
// Sends one 8-byte packet: A5, type, index, flags, value (3 bytes, high first), checksum.
// The checksum is the sum of bytes 1..6 modulo 256. `send` is ignored while busy.
module packet #(parameter DIV = 234) (
    input  wire        clk,
    input  wire        rst,
    input  wire        send,
    input  wire [7:0]  kind,
    input  wire [7:0]  index,
    input  wire [7:0]  flags,
    input  wire [23:0] value,
    output reg         busy = 1'b0,
    output wire        tx
);
    reg [47:0] body = 0;
    reg [2:0]  n = 0;
    reg [7:0]  sum = 0;
    wire       ready;
    wire [7:0] data = (n == 0) ? 8'hA5 : (n == 7) ? sum : body[47:40];

    always @(posedge clk) begin
        if (rst) begin
            busy <= 1'b0;
        end else if (!busy) begin
            if (send) begin
                body <= {kind, index, flags, value};
                n <= 0; sum <= 0; busy <= 1'b1;
            end
        end else if (ready) begin
            if (n != 0 && n != 7) begin
                sum <= sum + body[47:40];
                body <= body << 8;
            end
            if (n == 7) busy <= 1'b0;
            n <= n + 1'b1;
        end
    end

    uart_tx #(.DIV(DIV)) u_tx (
        .clk(clk), .rst(rst), .data(data), .valid(busy), .ready(ready), .tx(tx));
endmodule
