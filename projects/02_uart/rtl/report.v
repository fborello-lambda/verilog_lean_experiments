`default_nettype none
// On `start`, sends "NN bbbbbb\r\n": the value in decimal, then in binary.
// A start that arrives while a line is being sent is ignored.
module report #(parameter DIV = 234) (
    input  wire       clk,
    input  wire       rst,
    input  wire       start,
    input  wire [5:0] value,
    output wire       tx
);
    reg [5:0] held = 0;
    reg [3:0] index = 0;
    reg       busy = 1'b0;
    reg [7:0] data;
    wire      ready;

    wire [5:0] tens = held / 6'd10;
    wire [5:0] ones = held % 6'd10;

    always @* begin
        case (index)
            4'd0:    data = 8'h30 + tens;
            4'd1:    data = 8'h30 + ones;
            4'd2:    data = " ";
            4'd3:    data = 8'h30 + held[5];
            4'd4:    data = 8'h30 + held[4];
            4'd5:    data = 8'h30 + held[3];
            4'd6:    data = 8'h30 + held[2];
            4'd7:    data = 8'h30 + held[1];
            4'd8:    data = 8'h30 + held[0];
            4'd9:    data = 8'h0d;
            default: data = 8'h0a;
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            busy  <= 1'b0;
            index <= 0;
        end else if (!busy) begin
            if (start) begin
                held  <= value;
                index <= 0;
                busy  <= 1'b1;
            end
        end else if (ready) begin
            if (index == 4'd10) busy <= 1'b0;
            else index <= index + 1'b1;
        end
    end

    uart_tx #(.DIV(DIV)) u_tx (
        .clk(clk), .rst(rst), .data(data), .valid(busy), .ready(ready), .tx(tx));
endmodule
