`default_nettype none
// Multiplies two bytes by ANDing random bit streams, reporting the count of ones as the
// stream grows: after 16, 32, ... 32768 samples (index 4..15) and after the whole period of
// 65535 (index 16). The model is lean/Stoch.lean.
module stoch (
    input  wire        clk,
    input  wire        rst,
    input  wire        go,
    input  wire [7:0]  a,
    input  wire [7:0]  b,
    input  wire        correlated,
    input  wire        hold,         // wait before the next sample, while a report goes out
    output wire        busy,
    output reg         report = 1'b0,
    output reg  [4:0]  index = 0,
    output reg  [16:0] ones = 0
);
    function [15:0] leap(input [15:0] s);
        integer i;
        begin
            leap = s;
            for (i = 0; i < 16; i = i + 1)
                leap = {leap[14:0], leap[15] ^ leap[13] ^ leap[12] ^ leap[10]};
        end
    endfunction

    reg [15:0] s = 16'hACE1;
    reg [15:0] samples = 0;
    reg        running = 1'b0, corr_q = 0;
    reg [7:0]  a_q = 0, b_q = 0;
    assign busy = running;

    wire [7:0]  r1 = s[7:0];
    wire [7:0]  r2 = corr_q ? s[7:0] : s[15:8];
    wire        hit = r1 < a_q && r2 < b_q;
    wire [15:0] next = samples + 1'b1;
    wire        last = next == 16'hFFFF;
    wire        power = next >= 16 && (next & (next - 1'b1)) == 0;

    reg [4:0] log2;
    integer i;
    always @* begin
        log2 = 0;
        for (i = 0; i < 16; i = i + 1) if (next[i]) log2 = i[4:0];
    end

    always @(posedge clk) begin
        report <= 1'b0;
        if (rst) begin
            running <= 1'b0;
        end else if (!running) begin
            if (go) begin
                running <= 1'b1; s <= 16'hACE1; samples <= 0; ones <= 0;
                a_q <= a; b_q <= b; corr_q <= correlated;
            end
        end else if (!hold && !report) begin
            s <= leap(s);
            samples <= next;
            ones <= ones + hit;
            if (power || last) begin
                report <= 1'b1;
                index <= last ? 5'd16 : log2;
            end
            if (last) running <= 1'b0;
        end
    end
endmodule
