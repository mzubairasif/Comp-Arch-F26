`timescale 1ns / 1ps

module instructionMemory #(
    parameter OPERAND_LENGTH = 31,
    parameter MEM_FILE       = "program.mem"
) (
    input  wire [OPERAND_LENGTH:0] instAddress,
    output reg  [31:0]             instruction
);

    // 256 words (1024 bytes) of 32-bit RV32I instructions
    reg [31:0] memory [0:255];
    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            memory[i] = 32'h00000013; // NOP (addi x0, x0, 0)
        $readmemh(MEM_FILE, memory);
    end

    always @(*) begin
        if (instAddress[31:10] == 22'd0)
            instruction = memory[instAddress[9:2]];
        else
            instruction = 32'h00000013;
    end

endmodule
