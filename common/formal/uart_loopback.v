`default_nettype none
// uart_tx wired to uart_rx: every byte accepted by one must come out of the other.
module uart_loopback (input wire clk);
    (* anyseq *) wire [7:0] data;
    (* anyseq *) wire       valid;
    wire ready, line, got_valid, got_err;
    wire [7:0] got;

    reg [1:0] boot = 0;                 // let both ends come out of reset
    always @(posedge clk) if (boot != 2'd3) boot <= boot + 1'b1;
    wire rst = boot == 0;
    wire send = valid && boot == 2'd3;

    uart_tx #(.DIV(4)) u_tx (
        .clk(clk), .rst(rst), .data(data), .valid(send), .ready(ready), .tx(line));
    uart_rx #(.DIV(4)) u_rx (
        .clk(clk), .rst(rst), .rx(line), .data(got), .valid(got_valid), .err(got_err));

    // Bytes sent and not yet received, oldest in q0. The receiver reports a byte a few cycles
    // after its sampling point, so with a short DIV the next one may already have started.
    reg [7:0] q0 = 0, q1 = 0;
    reg [1:0] queued = 0;
    wire take = send && ready && !rst;
    wire [1:0] left = queued - got_valid;

    always @(posedge clk) begin
        assert (!got_err);
        if (got_valid) begin
            assert (queued != 0);
            assert (got == q0);
            q0 <= q1;
        end
        if (take) begin
            assert (left < 2);
            if (left == 0) q0 <= data;
            else q1 <= data;
        end
        queued <= left + take;
    end
endmodule
