`default_nettype none
// Enables one ring, counts its edges for `window` clk cycles, then raises `done` for a cycle.
// The counter runs on the ring itself. It is cleared while the ring settles and read only
// after the gate has had SETTLE cycles to close in the ring's clock domain.
module measure #(parameter SETTLE = 256) (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    input  wire [3:0]  ring,
    input  wire [23:0] window,
    input  wire [15:0] ro,
    output wire [15:0] en,
    output reg         busy = 1'b0,
    output reg         done = 1'b0,
    output reg  [23:0] count = 0
);
    localparam CLEAR = 2'd0, GATE = 2'd1, CLOSE = 2'd2;
    reg [1:0]  state = CLEAR;
    reg [3:0]  sel = 0;
    reg [23:0] timer = 0;
    reg        gate = 1'b0;
    reg        clear = 1'b1;

    assign en = busy ? (16'd1 << sel) : 16'd0;
    wire ro_clk = ro[sel];

    reg [1:0]  gate_sync = 0;
    reg [23:0] edges = 0;
    always @(posedge ro_clk or posedge clear) begin
        if (clear) begin
            gate_sync <= 0;
            edges <= 0;
        end else begin
            gate_sync <= {gate_sync[0], gate};
            if (gate_sync[1]) edges <= edges + 1'b1;
        end
    end

    always @(posedge clk) begin
        done <= 1'b0;
        if (rst) begin
            busy <= 1'b0; gate <= 1'b0; clear <= 1'b1;
        end else if (!busy) begin
            clear <= 1'b1;
            if (start) begin
                busy <= 1'b1; sel <= ring; state <= CLEAR; timer <= SETTLE;
            end
        end else if (timer != 0) begin
            timer <= timer - 1'b1;
            if (state == CLEAR && timer == SETTLE / 2) clear <= 1'b0;
        end else case (state)
            CLEAR:   begin gate <= 1'b1; state <= GATE; timer <= window; end
            GATE:    begin gate <= 1'b0; state <= CLOSE; timer <= SETTLE; end
            default: begin count <= edges; done <= 1'b1; busy <= 1'b0; end
        endcase
    end
endmodule
