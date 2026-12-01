`timescale 1ns / 1ps

module ALUControl (
    input  wire [1:0] ALUOp,
    input  wire [2:0] funct3,
    input  wire [6:0] funct7,
    output reg  [3:0] ALUControl
);

    always @(*) begin
        case (ALUOp)
            2'b00: ALUControl = 4'b0010; // ADD (LW, SW, ADDI, JALR)
            2'b01: begin                 // Branch comparison (BEQ, BNE, BLT, BGE)
                case (funct3)
                    3'b100,
                    3'b101:  ALUControl = 4'b0111; // SLT (signed < for BLT and BGE)
                    default: ALUControl = 4'b0110; // SUB (for BEQ, BNE)
                endcase
            end
            2'b10: begin                 // R-type
                case (funct3)
                    3'b000:  ALUControl = funct7[5] ? 4'b0110 : 4'b0010; // SUB / ADD
                    3'b001:  ALUControl = 4'b0100;                       // SLL
                    3'b100:  ALUControl = 4'b0011;                       // XOR
                    3'b101:  ALUControl = 4'b0101;                       // SRL
                    3'b110:  ALUControl = 4'b0001;                       // OR
                    3'b111:  ALUControl = 4'b0000;                       // AND
                    default: ALUControl = 4'b0010;
                endcase
            end
            2'b11: begin                 // I-type ALU (ADDI, ANDI)
                case (funct3)
                    3'b000:  ALUControl = 4'b0010; // ADDI
                    3'b111:  ALUControl = 4'b0000; // ANDI (Extra Instruction 3)
                    default: ALUControl = 4'b0010;
                endcase
            end
            default: ALUControl = 4'b0010;
        endcase
    end

endmodule
