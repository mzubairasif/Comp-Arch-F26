# ==============================================================================
# Unit Verification Assembly for the 4 New Instructions: LUI, BLT, ANDI, BGE
# Verifies:
#   1) LUI  : Upper 20-bit immediate load with 12 zero LSBs
#   2) ANDI : Bitwise AND with sign-extended 12-bit immediate
#   3) BLT  : Signed less-than branch (positive, equal, greater, and negative)
#   4) BGE  : Signed >= branch (greater, equal, less, signed neg/pos)
# Writes 0x00AA to LEDs (0x200) if all checks pass; 0x00EE on any failure.
# ==============================================================================

_start:
    li   s1, 512            # LED MMIO = 0x200
    li   s0, 0              # Pass bitmask (expect 0x1F = 5 passing groups)

    # --- Test 1: LUI ---
    lui  t0, 0x12345        # t0 = 0x12345000
    lui  t1, 0x00001        # t1 = 0x00001000
    addi t1, t1, 5          # t1 = 0x00001005
    # Verify t1 == 4101 using base shifts/sub: (1 << 12) + 5
    addi t2, x0, 1
    addi t3, x0, 12
    sll  t2, t2, t3
    addi t2, t2, 5
    bne  t1, t2, fail
    addi s0, s0, 1          # Bit 0 pass (LUI)

    # --- Test 2: ANDI ---
    addi t2, x0, 0xAB       # t2 = 0x000000AB
    andi t3, t2, 0x0F       # t3 = 0x0000000B (11)
    addi t4, x0, 11
    bne  t3, t4, fail
    andi t5, t2, -16        # t5 = 0xAB & 0xFFFFFFF0 = 0xA0 (160)
    addi t4, x0, 160
    bne  t5, t4, fail
    addi s0, s0, 2          # Bit 1 pass (ANDI)

    # --- Test 3a: BLT taken (3 < 5) ---
    addi t2, x0, 3
    addi t3, x0, 5
    blt  t2, t3, blt_pos_ok
    j    fail
blt_pos_ok:
    # --- Test 3b: BLT not taken (5 < 5) and (7 < 5) ---
    blt  t3, t3, fail
    addi t2, x0, 7
    blt  t2, t3, fail
    addi s0, s0, 4          # Bit 2 pass (BLT unsigned/positive)

    # --- Test 3c: BLT signed negative < positive (-3 < 2) ---
    addi t2, x0, -3
    addi t3, x0, 2
    blt  t2, t3, blt_neg_ok
    j    fail
blt_neg_ok:
    # --- Test 3d: BLT signed positive < negative (2 < -3 MUST NOT branch!) ---
    blt  t3, t2, fail
    addi s0, s0, 8          # Bit 3 pass (BLT signed negative)

    # --- Test 4a: BGE taken (7 >= 5) and equal (5 >= 5) ---
    addi t2, x0, 7
    addi t3, x0, 5
    bge  t2, t3, bge_gt_ok
    j    fail
bge_gt_ok:
    bge  t3, t3, bge_eq_ok
    j    fail
bge_eq_ok:
    # --- Test 4b: BGE not taken (3 >= 5 MUST NOT branch!) ---
    addi t2, x0, 3
    bge  t2, t3, fail

    # --- Test 4c: BGE signed (2 >= -3 taken; -3 >= 2 NOT taken) ---
    addi t2, x0, -3
    addi t3, x0, 2
    bge  t3, t2, bge_sgn_ok
    j    fail
bge_sgn_ok:
    bge  t2, t3, fail
    addi s0, s0, 16         # Bit 4 pass (BGE)

    # All tests passed -> write 0x00AA to LEDs
    addi t6, x0, 0xAA
    sw   t6, 0(s1)
done:
    j    done

fail:
    addi t6, x0, 0xEE
    sw   t6, 0(s1)
fail_loop:
    j    fail_loop
