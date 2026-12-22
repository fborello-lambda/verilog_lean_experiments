`default_nettype none
// Spiking network on the serial port. Commands:
//   0-9 a-f  stimulate neuron 0, 4, 8, ... 60
//   n        random background stimulation on or off
//   i        inhibition on (waves travel one way) or off (waves go both ways)
//   z        reset the network
// After every tick: three packets of kind 4 with the 64 spike bits (index 0 = neurons 0-23);
// flags carries the tick number.
module top #(parameter DIV = 234, parameter TICK = 900_000) (  // 30 ticks a second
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

    wire is_digit = cmd >= "0" && cmd <= "9";
    wire is_hex   = cmd >= "a" && cmd <= "f";
    wire [3:0] group = is_digit ? cmd[3:0] : cmd[3:0] + 4'd9;

    reg [$clog2(TICK)-1:0] timer = 0;
    wire tick = timer == TICK - 1;
    always @(posedge clk) timer <= (rst || tick) ? 0 : timer + 1'b1;

    reg        noise = 0, inhibit = 1;
    reg [63:0] stim = 0;
    reg [15:0] lfsr = 16'hACE1;
    wire       zap = rst || (cmd_valid && cmd == "z");
    wire       busy, done;
    always @(posedge clk) begin
        if (rst) begin
            noise <= 0; inhibit <= 1; stim <= 0;
        end else begin
            if (tick) begin
                lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};
                stim <= (noise && lfsr[9:7] == 0) ? (64'd1 << lfsr[5:0]) : 64'd0;
            end
            if (cmd_valid) begin
                if (cmd == "n") noise <= !noise;
                if (cmd == "i") inhibit <= !inhibit;
                if (is_digit || is_hex) stim[{group, 2'b00}] <= 1'b1;
            end
        end
    end

    wire [63:0] fired;
    snn u_snn (.clk(clk), .rst(zap), .tick(tick), .stim(stim), .inhibit(inhibit),
               .busy(busy), .done(done), .fired(fired));

    reg [1:0]  part = 3;
    reg [63:0] shot = 0;
    reg [7:0]  ticks = 0;
    wire       sending;
    wire       send = part != 3 && !sending;
    always @(posedge clk) begin
        if (rst) begin
            part <= 3; ticks <= 0;
        end else if (done) begin
            shot <= fired; part <= 0; ticks <= ticks + 1'b1;
        end else if (send) begin
            part <= part + 1'b1;
        end
    end
    wire [23:0] value = part == 0 ? shot[23:0] : part == 1 ? shot[47:24] : {8'd0, shot[63:48]};

    packet #(.DIV(DIV)) u_packet (
        .clk(clk), .rst(rst), .send(send), .kind(8'd4), .index({6'd0, part}), .flags(ticks),
        .value(value), .busy(sending), .tx(uart_tx));

    assign led_n = ~{noise, inhibit, |shot[63:48], |shot[47:32], |shot[31:16], |shot[15:0]};
endmodule
