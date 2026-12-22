`default_nettype none
// Counter whose output changes exactly one bit per enabled step.
module gray_counter #(parameter WIDTH = 6) (
    input  wire             clk,
    input  wire             rst,
    input  wire             en,
    output reg  [WIDTH-1:0] gray = 0
);
    reg [WIDTH-1:0] bin = 0;
    wire [WIDTH-1:0] next = bin + 1'b1;

    always @(posedge clk) begin
        if (rst) begin
            bin  <= 0;
            gray <= 0;
        end else if (en) begin
            bin  <= next;
            gray <= next ^ (next >> 1);
        end
    end

`ifdef FORMAL
    reg past_valid = 1'b0;
    always @(posedge clk) past_valid <= 1'b1;

    reg [WIDTH-1:0] diff;

    always @(posedge clk) begin
        diff = gray ^ $past(gray);
        // Invariant that makes the induction step go through.
        assert (gray == (bin ^ (bin >> 1)));
        if (past_valid && !$past(rst)) begin
            if ($past(en))
                assert (diff != 0 && (diff & (diff - 1'b1)) == 0);
            else
                assert (diff == 0);
        end
        if (past_valid && $past(rst))
            assert (gray == 0);
    end
`endif
endmodule
