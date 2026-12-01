`timescale 1ns / 1ps

module TopLevelProcessor #(
    parameter CLK_HALF_PERIOD = 50,            // 100 MHz / (2*50) = 1 MHz
    parameter DEBOUNCE_LIMIT  = 10000,         // 10 ms at 1 MHz
    parameter MEM_FILE        = "program.mem"
) (
    input  wire        clk,
    input  wire        btnU, // Hardware CPU reset
    input  wire        btnC, // Memory-mapped software reset button (0x304)
    input  wire [15:0] sw,   // Memory-mapped slide switches (0x300)
    output wire [15:0] led   // Memory-mapped LEDs (0x200)
);

    // -------------------------------------------------------------------------
    // 1. Clock Divider (100 MHz Basys-3 -> 1 MHz CPU Clock) & Button Debouncer
    // -------------------------------------------------------------------------
    wire clk_1mhz;
    wire fsm_reset_btn;

    clock_divider #(
        .HALF_PERIOD(CLK_HALF_PERIOD)
    ) clk_div_inst (
        .clk_in(clk),
        .rst(btnU),
        .clk_out(clk_1mhz)
    );

    debouncer #(
        .DEBOUNCE_LIMIT(DEBOUNCE_LIMIT)
    ) btn_debouncer_inst (
        .clk(clk_1mhz),
        .rst(btnU),
        .btn_in(btnC),
        .btn_out(fsm_reset_btn)
    );

    // -------------------------------------------------------------------------
    // 2. Instruction Fetch: Program Counter, PC+4 Adder, Instruction Memory
    // -------------------------------------------------------------------------
    wire [31:0] pc;
    wire [31:0] pc_next;
    wire [31:0] pc_plus4;
    wire [31:0] branch_target;
    wire [31:0] pc_branch_or_seq;
    wire [31:0] jalr_target;
    wire [31:0] instruction;

    ProgramCounter pc_inst (
        .clk(clk_1mhz),
        .rst(btnU),
        .pc_next(pc_next),
        .pc(pc)
    );

    pcAdder pc_adder_inst (
        .pc(pc),
        .pc_plus4(pc_plus4)
    );

    instructionMemory #(
        .OPERAND_LENGTH(31),
        .MEM_FILE(MEM_FILE)
    ) imem_inst (
        .instAddress(pc),
        .instruction(instruction)
    );

    // -------------------------------------------------------------------------
    // 3. Control Unit & ALU Control
    // -------------------------------------------------------------------------
    wire       RegWrite;
    wire       ALUSrc;
    wire       MemRead;
    wire       MemWrite;
    wire       MemtoReg;
    wire       Branch;
    wire       Jump;
    wire       JumpReg;
    wire       Lui;
    wire [1:0] ALUOp;
    wire [3:0] ALUControl_sig;

    MainControl main_ctrl_inst (
        .opcode(instruction[6:0]),
        .RegWrite(RegWrite),
        .ALUSrc(ALUSrc),
        .MemRead(MemRead),
        .MemWrite(MemWrite),
        .MemtoReg(MemtoReg),
        .Branch(Branch),
        .Jump(Jump),
        .JumpReg(JumpReg),
        .Lui(Lui),
        .ALUOp(ALUOp)
    );

    ALUControl alu_ctrl_inst (
        .ALUOp(ALUOp),
        .funct3(instruction[14:12]),
        .funct7(instruction[31:25]),
        .ALUControl(ALUControl_sig)
    );

    // -------------------------------------------------------------------------
    // 4. Register File & Immediate Generator
    // -------------------------------------------------------------------------
    wire [31:0] reg_rdata1;
    wire [31:0] reg_rdata2;
    wire [31:0] reg_wdata;
    wire [31:0] immExt;

    RegisterFile rf_inst (
        .clk(clk_1mhz),
        .rst(btnU),
        .RegWrite(RegWrite),
        .rs1(instruction[19:15]),
        .rs2(instruction[24:20]),
        .rd(instruction[11:7]),
        .writeData(reg_wdata),
        .readData1(reg_rdata1),
        .readData2(reg_rdata2)
    );

    immGen imm_gen_inst (
        .instruction(instruction),
        .immExt(immExt)
    );

    // -------------------------------------------------------------------------
    // 5. Execute Stage: ALUSrc Mux, ALU, Branch Adder & Next-PC Selection
    // -------------------------------------------------------------------------
    wire [31:0] alu_operand_b;
    wire [31:0] alu_result;
    wire        alu_zero;

    mux2 #(.WIDTH(32)) alu_src_mux (
        .in0(reg_rdata2),
        .in1(immExt),
        .sel(ALUSrc),
        .out(alu_operand_b)
    );

    ALU alu_inst (
        .A(reg_rdata1),
        .B(alu_operand_b),
        .ALUControl(ALUControl_sig),
        .ALUResult(alu_result),
        .Zero(alu_zero)
    );

    branchAdder branch_adder_inst (
        .pc(pc),
        .imm(immExt),
        .branch_target(branch_target)
    );

    // Branch Evaluation: BEQ (000), BNE (001), BLT (100), BGE (101)
    reg branch_taken;
    always @(*) begin
        case (instruction[14:12])
            3'b000:  branch_taken = alu_zero;       // BEQ (SUB == 0)
            3'b001:  branch_taken = ~alu_zero;      // BNE (SUB != 0)
            3'b100:  branch_taken = alu_result[0];  // BLT (ALU signed A < B)
            3'b101:  branch_taken = ~alu_result[0]; // BGE (ALU signed A >= B)
            default: branch_taken = 1'b0;
        endcase
    end

    wire PCSrc = (Branch & branch_taken) | Jump;
    assign jalr_target = alu_result & 32'hFFFFFFFE;

    mux2 #(.WIDTH(32)) pc_branch_mux (
        .in0(pc_plus4),
        .in1(branch_target),
        .sel(PCSrc),
        .out(pc_branch_or_seq)
    );

    mux2 #(.WIDTH(32)) pc_jalr_mux (
        .in0(pc_branch_or_seq),
        .in1(jalr_target),
        .sel(JumpReg),
        .out(pc_next)
    );

    // -------------------------------------------------------------------------
    // 6. Memory Stage: Address Decoder, Data Memory & Memory-Mapped I/O
    // -------------------------------------------------------------------------
    wire DataMemWrite, DataMemRead, LEDWrite, SwitchReadEnable, ResetReadEnable;
    wire DataMemSelect, LEDSelect, SwitchSelect, ResetSelect;

    AddressDecoder addr_dec_inst (
        .address(alu_result),
        .readEnable(MemRead),
        .writeEnable(MemWrite),
        .DataMemWrite(DataMemWrite),
        .DataMemRead(DataMemRead),
        .LEDWrite(LEDWrite),
        .SwitchReadEnable(SwitchReadEnable),
        .ResetReadEnable(ResetReadEnable),
        .DataMemSelect(DataMemSelect),
        .LEDSelect(LEDSelect),
        .SwitchSelect(SwitchSelect),
        .ResetSelect(ResetSelect)
    );

    wire [31:0] dmem_rdata;
    wire [31:0] sw_rdata;
    wire [31:0] rst_rdata;
    wire [31:0] mem_rdata;

    DataMemory dmem_inst (
        .clk(clk_1mhz),
        .rst(btnU),
        .MemWrite(DataMemWrite),
        .MemRead(DataMemRead),
        .address(alu_result[8:0]),
        .writeData(reg_rdata2),
        .readData(dmem_rdata)
    );

    led_interface led_inst (
        .clk(clk_1mhz),
        .rst(btnU),
        .writeEnable(LEDWrite),
        .writeData(reg_rdata2),
        .leds(led)
    );

    switch_interface sw_inst (
        .switches(sw),
        .readData(sw_rdata)
    );

    switch_interface rst_btn_inst (
        .switches({15'd0, fsm_reset_btn}),
        .readData(rst_rdata)
    );

    assign mem_rdata = DataMemRead      ? dmem_rdata :
                       SwitchReadEnable ? sw_rdata   :
                       ResetReadEnable  ? rst_rdata  :
                       32'd0;

    // -------------------------------------------------------------------------
    // 7. Write-Back Stage: MemtoReg, LUI & JAL/JALR Link Multiplexers
    // -------------------------------------------------------------------------
    wire [31:0] wb_mem_or_alu;
    wire [31:0] wb_lui_or_data;

    mux2 #(.WIDTH(32)) mem_to_reg_mux (
        .in0(alu_result),
        .in1(mem_rdata),
        .sel(MemtoReg),
        .out(wb_mem_or_alu)
    );

    mux2 #(.WIDTH(32)) lui_wb_mux (
        .in0(wb_mem_or_alu),
        .in1(immExt),
        .sel(Lui),
        .out(wb_lui_or_data)
    );

    mux2 #(.WIDTH(32)) link_wb_mux (
        .in0(wb_lui_or_data),
        .in1(pc_plus4),
        .sel(Jump | JumpReg),
        .out(reg_wdata)
    );

endmodule
