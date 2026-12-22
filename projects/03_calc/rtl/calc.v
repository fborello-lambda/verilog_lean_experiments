`default_nettype none
// Line calculator. Reads bytes; at CR or LF answers one line of the form
//     digit [digit] ('+' | '-' | '*') digit [digit]
// with the result, and any other non-empty line with "ERR". No spaces. A line that ends
// while the previous answer is still being sent is dropped whole.
module calc (
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] rx_data,
    input  wire       rx_valid,
    input  wire       rx_err,
    output reg  [7:0] tx_data,
    output wire       tx_valid,
    input  wire       tx_ready,
    output wire       busy,
    output reg  [5:0] shown = 0         // low bits of the last result, 0 after ERR
);
    localparam ADD = 2'd1, SUB = 2'd2, MUL = 2'd3;
    localparam IDLE = 2'd0, CONVERT = 2'd1, SEND = 2'd2;

    // Line being read.
    reg       bad = 1'b0;
    reg [1:0] na = 0, nb = 0, op = 0;
    reg [6:0] a = 0, b = 0;

    wire is_digit = rx_data >= "0" && rx_data <= "9";
    wire is_end = rx_data == 8'h0d || rx_data == 8'h0a;
    wire [1:0] code = rx_data == "+" ? ADD : rx_data == "-" ? SUB : rx_data == "*" ? MUL : 2'd0;
    wire [6:0] digit = rx_data[3:0];
    wire empty = !bad && na == 0 && op == 0;
    wire good = !bad && na != 0 && nb != 0 && op != 0;

    wire [13:0] product = a * b;
    wire [13:0] sum = a + b;
    wire negative = op == SUB && a < b;
    wire [13:0] magnitude = op == MUL ? product :
                            op == ADD ? sum :
                            negative  ? b - a : a - b;

    // Answer being built and sent.
    reg [1:0]  state = IDLE;
    reg        fail = 1'b0, neg = 1'b0;
    reg [13:0] rest = 0;
    reg [3:0]  thousands = 0, hundreds = 0, tens = 0;
    reg [2:0]  index = 0;               // 0 sign, 1..4 digits, 5 CR, 6 LF

    assign busy = state != IDLE;

    always @(posedge clk) begin
        if (rst) begin
            {bad, na, nb, op, a, b} <= 0;
            state <= IDLE;
            shown <= 0;
        end else begin
            if (rx_err) begin
                bad <= 1'b1;
            end else if (rx_valid) begin
                if (is_end) begin
                    {bad, na, nb, op, a, b} <= 0;
                    if (!empty && state == IDLE) begin
                        fail  <= !good;
                        neg   <= good && negative;
                        rest  <= magnitude;
                        shown <= good ? magnitude[5:0] : 6'd0;
                        {thousands, hundreds, tens} <= 0;
                        index <= 0;
                        state <= good ? CONVERT : SEND;
                    end
                end else if (is_digit && op == 0 && na != 2) begin
                    a  <= a * 7'd10 + digit;
                    na <= na + 1'b1;
                end else if (is_digit && op != 0 && nb != 2) begin
                    b  <= b * 7'd10 + digit;
                    nb <= nb + 1'b1;
                end else if (code != 0 && op == 0 && na != 0) begin
                    op <= code;
                end else begin
                    bad <= 1'b1;
                end
            end

            case (state)
                CONVERT:                // binary to decimal by repeated subtraction
                    if (rest >= 14'd1000) begin
                        rest <= rest - 14'd1000;
                        thousands <= thousands + 1'b1;
                    end else if (rest >= 14'd100) begin
                        rest <= rest - 14'd100;
                        hundreds <= hundreds + 1'b1;
                    end else if (rest >= 14'd10) begin
                        rest <= rest - 14'd10;
                        tens <= tens + 1'b1;
                    end else state <= SEND;
                SEND:
                    if (!tx_valid || tx_ready) begin
                        if (index == 3'd6) state <= IDLE;
                        else index <= index + 1'b1;
                    end
                default: ;
            endcase
        end
    end

    // Positions that print nothing (no sign, leading zeros) are skipped.
    reg print;
    always @* begin
        print = 1'b1;
        case (index)
            3'd0:    begin tx_data = "-";              print = neg; end
            3'd1:    begin tx_data = "0" + thousands;  print = thousands != 0; end
            3'd2:    begin tx_data = "0" + hundreds;   print = thousands != 0 || hundreds != 0; end
            3'd3:    begin tx_data = "0" + tens;
                           print = thousands != 0 || hundreds != 0 || tens != 0; end
            3'd4:    tx_data = "0" + rest[3:0];
            3'd5:    tx_data = 8'h0d;
            default: tx_data = 8'h0a;
        endcase
        if (fail) begin
            print = 1'b1;
            case (index)
                3'd0:    tx_data = "E";
                3'd1:    tx_data = "R";
                3'd2:    tx_data = "R";
                3'd3:    print = 1'b0;
                3'd4:    print = 1'b0;
                default: ;
            endcase
        end
    end

    assign tx_valid = state == SEND && print;
endmodule
