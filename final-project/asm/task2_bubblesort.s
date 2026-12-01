# ==============================================================================
# Task 2a / 2b: Iterative Bubble Sort with Stack, MMIO, and 4 New Instructions
#
# Uses ALL 4 newly implemented RV32I instructions:
#   1) LUI  : Loads 1 MHz delay loop upper constant (0x3D000 + 144 = 250,000)
#   2) BLT  : Signed comparison for adjacent element ordering (arr[j+1] < arr[j])
#   3) ANDI : Masks live Basys-3 slide switches sw[3:0] to a 4-bit value (0..15)
#   4) BGE  : Signed >= comparison for loop exit bounds (i >= n-1, j >= n-1-i, k >= 6)
#
# Stack Usage (nested subroutines):
#   _start -> bubble_sort (24-byte stack frame: ra, s0-s3)
#          -> swap_pair   (16-byte stack frame: ra, s0-s1)
#   _start -> delay       (8-byte stack frame: ra)
#
# Demo Behavior on Basys-3 (1 MHz CPU clock):
#   1. Wait for btnC press & release (LEDs stay 0 while idle).
#   2. Read sw[3:0] (masked via ANDI). If 0, clear LEDs and return to idle.
#   3. Build 6-element unsorted array in RAM: [13, 4, 15, 2, 9, sw[3:0]].
#   4. Sort ascending in-place via bubble_sort() -> swap_pair().
#   5. Repeatedly display sorted elements arr[0..5] on LEDs (~1s each via LUI).
#   6. Change switches anytime and press btnC once to capture new input & re-sort
#      (or set sw[3:0]=0 and press btnC to stop/clear LEDs).
# ==============================================================================

_start:
    li   sp, 508            # Stack pointer = top of 512-byte RAM (0x1FC)
    li   s1, 512            # s1 = 0x200 (MMIO LEDs)
    li   s2, 768            # s2 = 0x300 (MMIO Switches)
    li   s3, 772            # s3 = 0x304 (MMIO Capture / Reset button btnC)

wait_start:
    sw   zero, 0(s1)        # Clear LEDs while waiting

wait_btn_press:
    lw   t0, 0(s3)          # Wait for btnC press
    beqz t0, wait_btn_press

wait_btn_release:
    lw   t0, 0(s3)          # Wait for btnC release before capturing switches
    bnez t0, wait_btn_release

capture_and_sort:
    lw   t0, 0(s2)          # Read 16-bit slide switches
    andi s0, t0, 15         # NEW INSTRUCTION 3 (ANDI): mask sw[3:0] -> 0..15
    beqz s0, wait_start     # If sw[3:0] == 0, clear LEDs and remain idle

    # Initialize 6-element unsorted array in Data Memory starting at 0x000
    li   t0, 0              # Array base address = 0x000
    li   t1, 13
    sw   t1, 0(t0)          # arr[0] = 13
    li   t1, 4
    sw   t1, 4(t0)          # arr[1] = 4
    li   t1, 15
    sw   t1, 8(t0)          # arr[2] = 15
    li   t1, 2
    sw   t1, 12(t0)         # arr[3] = 2
    li   t1, 9
    sw   t1, 16(t0)         # arr[4] = 9
    sw   s0, 20(t0)         # arr[5] = masked switch input (1..15)

    # Call bubble_sort(base = 0x000, n = 6)
    li   a0, 0
    li   a1, 6
    jal  ra, bubble_sort

# Display sorted array arr[0..5] sequentially on LEDs until btnC is pressed
display_cycle:
    li   s4, 0              # index k = 0
    li   s5, 6              # length n = 6

display_loop:
    bge  s4, s5, display_blank # NEW INSTRUCTION 4 (BGE): exit when k >= 6
    li   t2, 2
    sll  t3, s4, t2            # byte offset = k * 4
    lw   t4, 0(t3)             # load sorted arr[k]
    sw   t4, 0(s1)             # output arr[k] to Basys-3 LEDs
    jal  ra, delay             # wait ~1 second (uses LUI)
    bnez a0, wait_btn_release  # btnC pressed -> release then capture new input
    addi s4, s4, 1             # k++
    j    display_loop

display_blank:
    sw   zero, 0(s1)           # Blank LEDs briefly between passes
    jal  ra, delay
    bnez a0, wait_btn_release  # btnC pressed -> release then capture new input
    j    display_cycle

# ==============================================================================
# Subroutine: bubble_sort(a0 = array base address, a1 = length n)
# ==============================================================================
bubble_sort:
    addi sp, sp, -24        # Allocate 24-byte stack frame
    sw   ra, 20(sp)         # Save return address
    sw   s0, 16(sp)         # Save callee-saved registers s0..s3
    sw   s1, 12(sp)
    sw   s2, 8(sp)
    sw   s3, 4(sp)

    mv   s0, a0             # s0 = base address
    mv   s1, a1             # s1 = n
    li   s2, 0              # s2 = outer loop index i = 0

outer_loop:
    addi t0, s1, -1         # t0 = n - 1
    bge  s2, t0, sort_done  # NEW INSTRUCTION 4 (BGE): exit when i >= n - 1
    li   s3, 0              # s3 = inner loop index j = 0
    sub  t1, t0, s2         # t1 = n - 1 - i

inner_loop:
    bge  s3, t1, next_outer # NEW INSTRUCTION 4 (BGE): exit when j >= n - 1 - i
    li   t2, 2
    sll  t3, s3, t2         # byte offset = j * 4
    add  t3, s0, t3         # t3 = &arr[j]
    lw   t4, 0(t3)          # t4 = arr[j]
    lw   t5, 4(t3)          # t5 = arr[j+1]
    blt  t5, t4, do_swap    # NEW INSTRUCTION 2 (BLT): if arr[j+1] < arr[j], swap!
    j    next_inner

do_swap:
    mv   a0, t3             # pass &arr[j] to nested subroutine swap_pair
    jal  ra, swap_pair      # nested call (preserves ra on stack!)

next_inner:
    addi s3, s3, 1          # j++
    j    inner_loop

next_outer:
    addi s2, s2, 1          # i++
    j    outer_loop

sort_done:
    lw   s3, 4(sp)          # Restore saved registers
    lw   s2, 8(sp)
    lw   s1, 12(sp)
    lw   s0, 16(sp)
    lw   ra, 20(sp)
    addi sp, sp, 24         # Deallocate stack frame
    ret

# ==============================================================================
# Nested Subroutine: swap_pair(a0 = pointer to arr[j])
# Swaps word at 0(a0) and word at 4(a0) in Data Memory.
# ==============================================================================
swap_pair:
    addi sp, sp, -16        # Allocate 16-byte stack frame
    sw   ra, 12(sp)
    sw   s0, 8(sp)
    sw   s1, 4(sp)

    lw   s0, 0(a0)          # s0 = arr[j]
    lw   s1, 4(a0)          # s1 = arr[j+1]
    sw   s1, 0(a0)          # arr[j]   = old arr[j+1]
    sw   s0, 4(a0)          # arr[j+1] = old arr[j]

    lw   s1, 4(sp)
    lw   s0, 8(sp)
    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

# ==============================================================================
# Subroutine: delay (~1.00 second at 1 MHz using LUI!)
# 4 cycles/iteration * 250,000 iterations = 1,000,000 cycles = 1.00 s at 1 MHz.
# Returns a0 = 0 on timeout, a0 = 1 if btnC (0x304) was pressed.
# ==============================================================================
delay:
    addi sp, sp, -8
    sw   ra, 4(sp)
    lui  t0, 0x0003D        # NEW INSTRUCTION 1 (LUI): t0 = 0x3D000 (249,856)
    addi t0, t0, 144        # t0 = 250,000 iterations (~1.00 s at 1 MHz)

delay_loop:
    lw   t1, 0(s3)          # Poll reset button btnC
    bnez t1, delay_abort
    addi t0, t0, -1
    bnez t0, delay_loop
    li   a0, 0
    lw   ra, 4(sp)
    addi sp, sp, 8
    ret

delay_abort:
    li   a0, 1
    lw   ra, 4(sp)
    addi sp, sp, 8
    ret
