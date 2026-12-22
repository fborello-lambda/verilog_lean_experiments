`default_nettype none
// 64 leaky integrate-and-fire neurons on a ring, one handled per clock cycle.
// A `tick` pulse updates all neurons, then delivers the spikes from a queue.
// The model is lean/Snn.lean.
module snn (
    input  wire        clk,
    input  wire        rst,
    input  wire        tick,
    input  wire [63:0] stim,     // sampled at tick
    input  wire        inhibit,  // sampled at tick
    output reg         busy = 1'b0,
    output reg         done = 1'b0,
    output reg  [63:0] fired = 0
);
    localparam signed [10:0] THRESHOLD = 100, STIMULUS = 200;
    localparam CLEAR = 2'd0, UPDATE = 2'd1, DELIVER = 2'd2, IDLE = 2'd3;

    reg [7:0]        v    [0:63];
    reg [1:0]        rest [0:63];
    reg signed [9:0] inp  [0:63];
    reg [5:0]        queue [0:63];
    reg [6:0]        head = 0, tail = 0;
    reg [1:0]        state = CLEAR;
    reg [1:0]        hop = 0;
    reg [5:0]        n = 0;
    reg [63:0]       stim_q = 0;
    reg              inhibit_q = 0;

    // Update of neuron n.
    wire [7:0]        vn = v[n];
    wire signed [10:0] sum = $signed({3'b0, vn - (vn >> 2)}) + inp[n]
                             + (stim_q[n] ? STIMULUS : 11'sd0);
    wire [7:0]        x = sum < 0 ? 8'd0 : sum > 11'sd255 ? 8'd255 : sum[7:0];
    wire              resting = rest[n] != 0;
    wire              fire = !resting && $signed({3'b0, x}) >= THRESHOLD;

    // Delivery of one synapse of the spike at the head of the queue.
    wire [5:0] j = queue[head[5:0]];
    wire [5:0] t = hop == 0 ? j + 6'd1 : hop == 1 ? j + 6'd2 : hop == 2 ? j - 6'd1 : j - 6'd2;
    wire signed [9:0] w = hop == 0 ? 10'sd120 : hop == 1 ? 10'sd40
                        : inhibit_q ? -10'sd80 : hop == 2 ? 10'sd120 : 10'sd40;
    wire signed [10:0] acc = inp[t] + w;
    wire signed [9:0]  acc_sat = acc > 11'sd255 ? 10'sd255 : acc < -11'sd255 ? -10'sd255 : acc[9:0];

    // One write port for the input memory.
    wire              inp_we = state != IDLE;
    wire [5:0]        inp_addr = state == DELIVER ? t : n;
    wire signed [9:0] inp_next = state == DELIVER ? acc_sat : 10'sd0;

    always @(posedge clk) begin
        if (inp_we && (state != DELIVER || head != tail)) inp[inp_addr] <= inp_next;
        if (state == CLEAR || state == UPDATE) begin
            v[n]    <= (state == CLEAR || resting || fire) ? 8'd0 : x;
            rest[n] <= state == CLEAR ? 2'd0 : resting ? rest[n] - 1'b1 : fire ? 2'd2 : 2'd0;
        end
        if (state == UPDATE && fire) queue[tail[5:0]] <= n;
    end

    always @(posedge clk) begin
        done <= 1'b0;
        if (rst) begin
            state <= CLEAR; n <= 0; busy <= 1'b1; head <= 0; tail <= 0; fired <= 0;
        end else case (state)
            CLEAR: begin
                n <= n + 1'b1;
                if (n == 63) begin state <= IDLE; busy <= 1'b0; end
            end
            UPDATE: begin
                if (fire) tail <= tail + 1'b1;
                fired <= {fire, fired[63:1]};
                n <= n + 1'b1;
                if (n == 63) begin state <= DELIVER; hop <= 0; end
            end
            DELIVER: begin
                if (head == tail) begin
                    state <= IDLE; busy <= 1'b0; done <= 1'b1;
                end else begin
                    hop <= hop + 1'b1;
                    if (hop == 3) head <= head + 1'b1;
                end
            end
            default: if (tick) begin
                state <= UPDATE; busy <= 1'b1; n <= 0; head <= 0; tail <= 0;
                stim_q <= stim; inhibit_q <= inhibit;
            end
        endcase
    end

`ifdef FORMAL
    // The queue holds at most one spike per neuron and tick, so it cannot overflow.
    always @* begin
        if (!rst) begin
            assert (head <= tail);
            assert (tail <= 64);
            if (state == UPDATE) assert (tail <= n && head == 0);
        end
    end
`endif
endmodule
