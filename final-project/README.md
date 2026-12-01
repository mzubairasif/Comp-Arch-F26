# Single-Cycle RV32I RISC-V Processor — Course Project

**Course:** EE/CE 321L/371L — Computer Architecture Lab (Fall 2026)  
**Team Members:** Muhammad Zubair Asif (`ma11925`), Muhammad Khan (`mk11071`) — Section T1  
**Target Board:** Digilent Basys-3 (Xilinx Artix-7 `xc7a35tcpg236-1`), Vivado 2020.1  

## Repository Structure

```text
├── rtl/            # 17 synthesizable Verilog RTL modules + program.mem
├── tb/             # Self-checking Verilog testbenches (Task 1, Extra Instructions, Task 2)
├── constraints/    # Basys-3 XDC pin & clock constraints (100 MHz -> 1 MHz)
├── asm/            # RV32I assembly programs (.s), assembled hex (.mem), and assemble.py
├── reports/        # Post-implementation Vivado utilization, timing, power, and DRC reports
└── report/         # Project report (CA_Project_Report.pdf, CA_Project_Report.tex, figures/)
```

## Implemented ISA & Extensions

- **Base RV32I Processor:** `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `ADDI`, `LW`, `SW`, `BEQ`, `BNE`, `JAL`, `JALR`
- **4 Additional Instructions Implemented (3 Required + 1 Bonus):**
  1. **`LUI`** (`0x37`): U-type upper immediate (`immGen.v`, `MainControl.v`, `TopLevelProcessor.v`)
  2. **`BLT`** (`0x63`, `funct3=100`): Signed less-than branch via ALU `SLT` (`ALUControl.v`, `ALU.v`, `TopLevelProcessor.v`)
  3. **`ANDI`** (`0x13`, `funct3=111`): I-type bitwise AND immediate (`MainControl.v`, `ALUControl.v`)
  4. **`BGE`** (`0x63`, `funct3=101`, *Bonus*): Signed greater-or-equal branch via ALU `SLT` inverse (`ALUControl.v`, `TopLevelProcessor.v`)

## Memory-Mapped I/O (1 MHz Processor Clock)

| Address Range | Peripheral / Memory | Access |
|---|---|---|
| `0x000` – `0x1FF` | Data Memory (128 × 32-bit words, stack `sp = 508`) | Read / Write |
| `0x200` | On-board LEDs (`led[15:0]`) | Write-only |
| `0x300` | Slide Switches (`sw[15:0]`) | Read-only |
| `0x304` | Debounced Center Push-Button (`btnC`) | Read-only |

## Running Simulations (Vivado `xsim`)

From the repository root:

```powershell
$viv = "D:\Xilinx\Vivado\2020.1\bin"
$rtl = Get-ChildItem rtl\*.v | ForEach-Object { $_.FullName }

# Task 1: Lab 10 Countdown FSM
& "$viv\xvlog.bat" @rtl tb\tb_task1_fsm.v
& "$viv\xelab.bat" -debug typical tb_task1_fsm -s sim_task1
& "$viv\xsim.bat" sim_task1 -runall

# Extra Instructions Unit Test (LUI, BLT, ANDI, BGE)
& "$viv\xvlog.bat" @rtl tb\tb_new_instructions.v
& "$viv\xelab.bat" -debug typical tb_new_instructions -s sim_new_inst
& "$viv\xsim.bat" sim_new_inst -runall

# Task 2a/2b: Iterative Bubble Sort
& "$viv\xvlog.bat" @rtl tb\tb_task2_bubblesort.v
& "$viv\xelab.bat" -debug typical tb_task2_bubblesort -s sim_task2
& "$viv\xsim.bat" sim_task2 -runall
```

## Basys-3 Hardware Operation (Task 2b Bubble Sort)
1. Set switches `sw[3:0]` to a value between `1` and `15` (upper switches are masked out via `ANDI`).
2. Press and release `btnC` once to capture `sw[3:0]`, sort `[13, 4, 15, 2, 9, sw[3:0]]`, and display sorted values on `led[15:0]` (~1 s each via `LUI` delay).
3. Change `sw[3:0]` anytime and press `btnC` once to re-sort with the new value (or set `sw[3:0] = 0` and press `btnC` to clear LEDs). Press `btnU` for full hardware reset.
