`timescale 1ns / 1ps

module MainControl (
    input  wire [6:0] opcode,
    output reg        RegWrite,
    output reg        ALUSrc,
    output reg        MemRead,
    output reg        MemWrite,
    output reg        MemtoReg,
    output reg        Branch,
    output reg        Jump,
    output reg        JumpReg,
    output reg        Lui,
    output reg  [1:0] ALUOp
);

    always @(*) begin
        // Default values prevent inferred latches
        RegWrite = 1'b0;
        ALUSrc   = 1'b0;
        MemRead  = 1'b0;
        MemWrite = 1'b0;
        MemtoReg = 1'b0;
        Branch   = 1'b0;
        Jump     = 1'b0;
        JumpReg  = 1'b0;
        Lui      = 1'b0;
        ALUOp    = 2'b00;

        case (opcode)
            7'b0110011: begin // R-type (ADD, SUB, AND, OR, XOR, SLL, SRL)
                RegWrite = 1'b1;
                ALUOp    = 2'b10;
            end
            7'b0010011: begin // I-type ALU (ADDI, ANDI - Extra Instruction 3)
                RegWrite = 1'b1;
                ALUSrc   = 1'b1;
                ALUOp    = 2'b11;
            end
            7'b0000011: begin // Load (LW)
                RegWrite = 1'b1;
                ALUSrc   = 1'b1;
                MemRead  = 1'b1;
                MemtoReg = 1'b1;
                ALUOp    = 2'b00;
            end
            7'b0100011: begin // Store (SW)
                ALUSrc   = 1'b1;
                MemWrite = 1'b1;
                ALUOp    = 2'b00;
            end
            7'b1100011: begin // Branch (base: BEQ, BNE)
                Branch   = 1'b1;
                ALUOp    = 2'b01;
            end
            7'b1101111: begin // JAL
                RegWrite = 1'b1;
                Jump     = 1'b1;
            end
            7'b1100111: begin // JALR
                RegWrite = 1'b1;
                ALUSrc   = 1'b1;
                JumpReg  = 1'b1;
                ALUOp    = 2'b00;
            end
            7'b0110111: begin // LUI (Extra Instruction 1)
                RegWrite = 1'b1;
                Lui      = 1'b1;
            end
            default: begin
                RegWrite = 1'b0;
            end
        endcase
    end

endmodule
