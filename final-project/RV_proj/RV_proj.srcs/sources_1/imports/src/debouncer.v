`timescale 1ns / 1ps

module debouncer #(
    parameter DEBOUNCE_LIMIT = 10000 // 10 ms at 1 MHz
) (
    input  wire clk,
    input  wire rst,
    input  wire btn_in,
    output reg  btn_out = 1'b0
);

    reg        sync_0  = 1'b0;
    reg        sync_1  = 1'b0;
    reg [15:0] counter = 16'd0;

    always @(posedge clk) begin
        if (rst) begin
            sync_0  <= 1'b0;
            sync_1  <= 1'b0;
            counter <= 16'd0;
            btn_out <= 1'b0;
        end else begin
            sync_0 <= btn_in;
            sync_1 <= sync_0;
            if (sync_1 == btn_out) begin
                counter <= 16'd0;
            end else if (counter >= DEBOUNCE_LIMIT - 1) begin
                btn_out <= sync_1;
                counter <= 16'd0;
            end else begin
                counter <= counter + 16'd1;
            end
        end
    end

endmodule
