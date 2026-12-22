`default_nettype none
// Draws the Mandelbrot set and streams it over the serial port, one row per message.
//
// Command, 15 bytes: 'V' x0[4] y0[4] step[3] maxit id sum
//   x0, y0: top-left point, signed Q4.24, big-endian, each within +-2.5
//   step:   distance between pixels, 1 .. 2^19
//   sum:    low byte of the sum of the 14 bytes before it
// A good command abandons the current picture and starts the new one. Anything else is
// ignored.
// Row message: A5 5A id row pixel[WIDTH] sum, sum over id, row and the pixels.
module top #(
    parameter DIV    = 234,
    parameter WIDTH  = 160,
    parameter HEIGHT = 120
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

    wire [7:0] rx_data;
    wire       rx_valid, rx_err;
    uart_rx #(.DIV(DIV)) u_rx (
        .clk(clk), .rst(rst), .rx(uart_rx), .data(rx_data), .valid(rx_valid), .err(rx_err));

    // Command: collect 13 bytes after 'V', then compare the sum byte.
    reg [103:0] shift = 0;     // x0, y0, step, maxit, id
    reg [3:0]   have = 0;      // 0: waiting for 'V'; else bytes taken, counting the 'V'
    reg [7:0]   check = 0;
    wire signed [31:0] new_x = shift[103:72];
    wire signed [31:0] new_y = shift[71:40];
    wire [23:0]        new_step = shift[39:16];
    wire signed [31:0] limit = 32'sh2800000;  // 2.5
    wire in_range = new_x >= -limit && new_x <= limit && new_y >= -limit && new_y <= limit
                    && new_step != 0 && new_step <= 24'h080000;
    wire accept = rx_valid && have == 14 && rx_data == check && in_range;
    always @(posedge clk) begin
        if (rst || rx_err) have <= 0;
        else if (rx_valid) begin
            if (have == 0) begin
                if (rx_data == "V") begin have <= 1; check <= "V"; end
            end else if (have == 14) begin
                have <= 0;
            end else begin
                shift <= {shift[95:0], rx_data};
                check <= check + rx_data;
                have <= have + 1'b1;
            end
        end
    end

    // The view being drawn. It starts as the whole set.
    reg signed [27:0] x0 = -28'sd37748736;   // -2.25
    reg signed [27:0] y0 = -28'sd21289370;
    reg [19:0]        step = 20'd357914;     // 3.4 / 160
    reg [7:0]         maxit = 8'd64, id = 0;

    // Serial side: one byte at a time.
    localparam HEAD1 = 0, HEAD2 = 1, ID = 2, ROW = 3, PIXEL = 4, SUM = 5, IDLE = 6;
    reg [2:0] phase = IDLE;
    reg [7:0] col = 0, row = 0, sum = 0;
    reg signed [27:0] cx = 0, cy = 0;
    reg       start = 0, begin_frame = 1;
    reg       have_pixel = 0;
    wire      done;
    wire [7:0] count;

    mandel u_core (.clk(clk), .start(start), .cx(cx), .cy(cy), .maxit(maxit),
                   .done(done), .count(count));

    wire       ready;
    wire       valid = phase != IDLE && (phase != PIXEL || have_pixel);
    wire [7:0] tx_data = phase == HEAD1 ? 8'hA5 : phase == HEAD2 ? 8'h5A
                       : phase == ID ? id : phase == ROW ? row
                       : phase == PIXEL ? count : sum;
    uart_tx #(.DIV(DIV)) u_tx (
        .clk(clk), .rst(rst), .data(tx_data), .valid(valid), .ready(ready), .tx(uart_tx));
    wire sent = valid && ready;

    wire last_col = col == WIDTH - 1;
    wire last_row = row == HEIGHT - 1;

    always @(posedge clk) begin
        start <= 1'b0;
        if (done) have_pixel <= 1'b1;
        if (rst) begin
            phase <= IDLE; begin_frame <= 1'b1; have_pixel <= 0;
        end else if (accept) begin
            x0 <= new_x[27:0]; y0 <= new_y[27:0]; step <= new_step[19:0];
            maxit <= shift[15:8]; id <= shift[7:0];
            phase <= IDLE; begin_frame <= 1'b1; have_pixel <= 0;
        end else if (begin_frame) begin
            begin_frame <= 1'b0;
            row <= 0; col <= 0; cx <= x0; cy <= y0;
            start <= 1'b1; have_pixel <= 0; phase <= HEAD1;
        end else if (sent) begin
            case (phase)
                HEAD1: phase <= HEAD2;
                HEAD2: begin phase <= ID; sum <= 0; end
                ID:    begin phase <= ROW; sum <= id; end
                ROW:   begin phase <= PIXEL; sum <= sum + row; end
                PIXEL: begin
                    // The byte is taken; work on the next pixel while it is on the wire.
                    sum <= sum + count;
                    have_pixel <= 1'b0;
                    if (last_col) phase <= SUM;
                    else begin
                        col <= col + 1'b1;
                        cx <= cx + $signed({8'd0, step});
                        start <= 1'b1;
                    end
                end
                SUM: begin
                    if (last_row) phase <= IDLE;
                    else begin
                        row <= row + 1'b1; col <= 0; cx <= x0;
                        cy <= cy + $signed({8'd0, step});
                        start <= 1'b1; phase <= HEAD1;
                    end
                end
                default: phase <= IDLE;
            endcase
        end
    end

    assign led_n = ~(phase == IDLE ? 6'd0 : row[6:1]);
endmodule
