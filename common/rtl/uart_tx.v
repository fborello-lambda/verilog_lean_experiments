`default_nettype none
// UART transmitter, 8N1, LSB first. A byte is taken on a cycle where valid and ready are
// both high. DIV is clock cycles per bit (at least 2); 234 is 115200 baud at 27 MHz.
module uart_tx #(parameter DIV = 234) (
    input  wire       clk,
    input  wire       rst,
    input  wire [7:0] data,
    input  wire       valid,
    output wire       ready,
    output wire       tx
);
    reg [9:0] shift = 10'h3ff;          // frame being sent, bit 0 is on the wire
    reg [3:0] bits = 0;                 // bits left, 0 when idle
    reg [$clog2(DIV)-1:0] count = 0;

    assign ready = (bits == 0);
    assign tx = shift[0];

    always @(posedge clk) begin
        if (rst) begin
            shift <= 10'h3ff;
            bits  <= 0;
            count <= 0;
        end else if (ready) begin
            if (valid) begin
                shift <= {1'b1, data, 1'b0};
                bits  <= 4'd10;
                count <= 0;
            end
        end else if (count == DIV - 1) begin
            shift <= {1'b1, shift[9:1]};
            bits  <= bits - 1'b1;
            count <= 0;
        end else begin
            count <= count + 1'b1;
        end
    end

`ifdef FORMAL
    reg past_valid = 1'b0;
    always @(posedge clk) past_valid <= 1'b1;

    // Reference: the accepted byte and the cycles elapsed since it was accepted.
    reg [7:0] held = 0;
    integer t = 0;
    always @(posedge clk) begin
        if (ready && valid && !rst) begin
            held <= data;
            t <= 0;
        end else if (!ready) begin
            t <= t + 1;
        end
    end

    wire [9:0] frame = {1'b1, held, 1'b0};
    wire [19:0] padded = {10'h3ff, frame};

    always @(posedge clk) begin
        if (ready) begin
            assert (shift == 10'h3ff);      // line idles high
        end else begin
            assert (t >= 0 && t < 10 * DIV);
            assert (bits == 10 - t / DIV);
            assert (count == t % DIV);
            assert (shift == padded[t / DIV +: 10]);
            assert (tx == frame[t / DIV]);  // each frame bit lasts DIV cycles
        end
        if (past_valid && !$past(rst)) begin
            if ($past(ready && valid))
                assert (!ready);
            if ($past(!ready) && ready)
                assert ($past(t) == 10 * DIV - 1);  // no frame is cut short
        end
    end
`endif
endmodule
