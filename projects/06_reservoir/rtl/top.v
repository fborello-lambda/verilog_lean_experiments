`default_nettype none
// Physical reservoir on the serial port. Commands:
//   g  run 1024 steps with random input bits, then send them all
//   h  cycle the step length: 2, 4, 16 or 64 clock cycles
//   m  switch between the loops and the clocked version of the same wiring, which
//      updates every node exactly once per step
// Two packets of kind 6 per step: index 0 = state[23:0], index 1 = state[31:24];
// flags bit 0 is the input bit of that step, bits 2:1 the step length setting, bit 3 the mode.
module top #(parameter DIV = 234) (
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

    wire [7:0] cmd;
    wire       cmd_valid, cmd_err;
    uart_rx #(.DIV(DIV)) u_rx (
        .clk(clk), .rst(rst), .rx(uart_rx), .data(cmd), .valid(cmd_valid), .err(cmd_err));

    localparam IDLE = 3'd0, WARM = 3'd1, RUN = 3'd2, LOAD = 3'd3, LOW = 3'd4, HIGH = 3'd5;
    reg [2:0]  state = IDLE;
    reg [1:0]  speed = 1;
    reg [6:0]  wait_cnt = 0;
    reg [9:0]  step = 0;
    reg [15:0] lfsr = 16'hACE1;
    reg        enable = 0, u = 0;
    reg        clocked = 0;
    reg [31:0] held = 0;  // node values in clocked mode
    wire [31:0] next;
    nodes_step u_step (.u(u), .f(held), .next(next));

    wire [6:0] last_wait = speed == 0 ? 7'd1 : speed == 1 ? 7'd3 : speed == 2 ? 7'd15 : 7'd63;

    wire [31:0] raw, sampled;
`ifdef CUT  // timing analysis only: registers in place of the loops
    reg [31:0] cut = 0;
    always @(posedge clk) cut <= {32{u & enable}};
    assign raw = cut;
`else
    nodes u_nodes (.u(u), .enable(enable), .f(raw));
`endif
    raw_sync u_raw (.clk(clk), .d(raw), .q(sampled));

    reg [32:0] mem [0:1023];
    reg [32:0] word = 0;
    wire       record = state == RUN && wait_cnt == last_wait;
    always @(posedge clk) begin
        if (record) mem[step] <= {u, clocked ? next : sampled};
        word <= mem[step];
    end

    wire sending;
    wire send = (state == LOW || state == HIGH) && !sending;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE; enable <= 0; u <= 0; speed <= 1; clocked <= 0;
        end else case (state)
            IDLE: if (cmd_valid) begin
                if (cmd == "h") speed <= speed + 1'b1;
                if (cmd == "m") clocked <= !clocked;
                if (cmd == "g") begin
                    state <= WARM; enable <= !clocked; step <= 0; wait_cnt <= 0; held <= 0;
                end
            end
            WARM: begin
                wait_cnt <= wait_cnt + 1'b1;
                if (wait_cnt == 127) begin state <= RUN; wait_cnt <= 0; end
            end
            RUN: begin
                wait_cnt <= wait_cnt + 1'b1;
                if (wait_cnt == last_wait) begin
                    wait_cnt <= 0;
                    held <= next;
                    lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
                    u <= lfsr[15];
                    step <= step + 1'b1;
                    if (step == 1023) begin state <= LOAD; enable <= 0; u <= 0; end
                end
            end
            LOAD: state <= LOW;  // the memory needs a cycle to read
            LOW:  if (send) state <= HIGH;
            HIGH: if (send) begin
                step <= step + 1'b1;
                state <= step == 1023 ? IDLE : LOAD;
            end
            default: state <= IDLE;
        endcase
    end

    wire [23:0] value = state == HIGH ? {16'd0, word[31:24]} : word[23:0];
    packet #(.DIV(DIV)) u_packet (
        .clk(clk), .rst(rst), .send(send), .kind(8'd6), .index({7'd0, state == HIGH}),
        .flags({4'd0, clocked, speed, word[32]}), .value(value), .busy(sending), .tx(uart_tx));

    assign led_n = ~{state != IDLE, enable, 1'b0, clocked, speed};
endmodule
