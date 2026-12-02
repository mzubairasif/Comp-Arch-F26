`timescale 1ns / 1ps

module DataMemory (
    input  wire        clk,
    input  wire        rst,
    input  wire        MemWrite,
    input  wire        MemRead,
    input  wire [8:0]  address,
    input  wire [31:0] writeData,
    output wire [31:0] readData
);

    // 128 words = 512 bytes (byte addresses 0x000 to 0x1FC)
    reg [31:0] mem [0:127];
    integer i;

    initial begin
        for (i = 0; i < 128; i = i + 1)
            mem[i] = 32'd0;
    end

    always @(posedge clk) begin
        if (rst) begin
            for (i = 0; i < 128; i = i + 1)
                mem[i] <= 32'd0;
        end else if (MemWrite) begin
            mem[address[8:2]] <= writeData;
        end
    end

    assign readData = MemRead ? mem[address[8:2]] : 32'd0;

endmodule
