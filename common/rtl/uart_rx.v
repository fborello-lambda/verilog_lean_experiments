`default_nettype none
// UART receiver, 8N1, LSB first. `valid` pulses for one cycle with each good byte; `err`
// pulses when the stop bit is low (wrong baud rate, noise, break). A start pulse shorter
// than half a bit is ignored. DIV is clock cycles per bit (at least 4).
module uart_rx #(parameter DIV = 234) (
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output reg  [7:0] data = 0,
    output reg        valid = 1'b0,
    output reg        err = 1'b0
);
    localparam IDLE = 2'd0, START = 2'd1, BITS = 2'd2, BROKEN = 2'd3;

    reg meta = 1'b1, line = 1'b1;       // synchronizer, idle level at power-up
    always @(posedge clk) {line, meta} <= {meta, rx};

    reg [1:0] state = IDLE;
    reg [3:0] n = 0;                    // bits sampled: 0..7 data, 8 stop
    reg [$clog2(DIV)-1:0] count = 0;

    always @(posedge clk) begin
        valid <= 1'b0;
        err   <= 1'b0;
        if (rst) begin
            state <= BROKEN;            // wait for an idle line before listening
        end else case (state)
            IDLE: begin
                count <= 0;
                if (!line) state <= START;
            end
            START:                      // check again in the middle of the start bit
                if (count == DIV / 2 - 1) begin
                    state <= line ? IDLE : BITS;
                    count <= 0;
                    n     <= 0;
                end else count <= count + 1'b1;
            BITS:
                if (count == DIV - 1) begin
                    count <= 0;
                    n     <= n + 1'b1;
                    if (n != 4'd8) data <= {line, data[7:1]};
                    else if (line) begin
                        valid <= 1'b1;
                        state <= IDLE;
                    end else begin
                        err   <= 1'b1;
                        state <= BROKEN;
                    end
                end else count <= count + 1'b1;
            BROKEN:
                if (line) state <= IDLE;
        endcase
    end
endmodule
