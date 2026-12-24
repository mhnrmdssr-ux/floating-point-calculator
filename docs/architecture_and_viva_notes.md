# 16-bit Floating-Point Calculator — Architecture & Viva Notes

## 1. Number Format (Custom FP16, Excess-31)

| Field | Bits | Width | Notes |
|---|---|---|---|
| Sign (`S`) | `[15]` | 1 | `0` = positive, `1` = negative |
| Exponent (`E`) | `[14:9]` | 6 | Biased by **31** (normal range `E = 1..62` → `2^-30 .. 2^+31`) |
| Mantissa (`M`) | `[8:0]` | 9 | Fractional part of `1.M` (10-bit significand with implicit `1`) |

- **Normal**: `(-1)^S × 1.M × 2^(E - 31)` (`1 ≤ E ≤ 62`)
- **Zero**: `E = 0, M = 0` (subnormal inputs with `E = 0, M ≠ 0` are flushed to zero)
- **Infinity**: `E = 63 (0x3F), M = 0`
- **NaN**: `E = 63 (0x3F), M ≠ 0` (canonical output NaN = `0x7F00`)

### Quick Hex Reference for Demo
| Value | Binary (`S \| EEEEEE \| MMMMMMMMM`) | Hex |
|---|---|---|
| `+0.0` | `0 \| 000000 \| 000000000` | `0x0000` |
| `-0.0` | `1 \| 000000 \| 000000000` | `0x8000` |
| `1.0` | `0 \| 011111 \| 000000000` | `0x3E00` |
| `1.5` | `0 \| 011111 \| 100000000` | `0x3F00` |
| `2.0` | `0 \| 100000 \| 000000000` | `0x4000` |
| `-2.0` | `1 \| 100000 \| 000000000` | `0xC000` |
| `3.0` | `0 \| 100000 \| 100000000` | `0x4100` |
| `6.0` | `0 \| 100001 \| 100000000` | `0x4300` |
| `+inf` | `0 \| 111111 \| 000000000` | `0x7E00` |
| `-inf` | `1 \| 111111 \| 000000000` | `0xFE00` |
| `NaN` | `0 \| 111111 \| 100000000` | `0x7F00` |

---

## 2. Block Diagram

```mermaid
flowchart LR
    subgraph IO["Nexys A7 Hardware I/O"]
        SW["SW15..SW0"]
        BTN["BTNL, BTNR, BTNU, BTNC"]
        RST["CPU_RESETN"]
        LEDS["LED3..0: NaN, Inf, Zero, Done"]
        SEG["7-Seg: AN7=Op, AN3..0=Hex"]
    end

    subgraph CTRL_IF["Input Conditioning & Registers"]
        DB["debouncer + one-pulse"]
        REGS["operand_regs (A, B, op)"]
    end

    subgraph FPU["fpu_core"]
        FSM["fpu_fsm (Controller)"]
        subgraph DP["fpu_datapath"]
            UNP["unpack_detect"]
            ECMP["exp_compare"]
            ALN["align_shifter (GRS)"]
            MALU["mantissa_alu (+ / -)"]
            MUL["mantissa_mul (x)"]
            DIV["mantissa_div (/)"]
            NORM["normalizer"]
            RND["rounder (RNE)"]
            PACK["packer"]
        end
        FSM <-->|"enables / status"| DP
    end

    DRV["seven_seg_driver"]

    BTN --> DB --> REGS
    SW --> REGS
    RST --> DB
    DB -->|"start pulse"| FSM
    REGS -->|"A, B, op"| DP
    PACK -->|"result, flags"| LEDS
    FSM -->|"done"| LEDS
    REGS -->|"A/B/Result, op"| DRV
    PACK -->|"result"| DRV
    DRV --> SEG
```

---

## 3. FSM State Diagram (Phase 1 + Phase 2)

```mermaid
stateDiagram-v2
    [*] --> ST_IDLE
    ST_IDLE --> ST_UNPACK : start = '1'
    ST_UNPACK --> ST_PACK : special_case = '1'
    ST_UNPACK --> ST_ALIGN : op in {ADD, SUB}
    ST_UNPACK --> ST_EXEC_MUL : op = MUL
    ST_UNPACK --> ST_DIV_START : op = DIV
    ST_ALIGN --> ST_EXEC_ADDSUB : next cycle
    ST_EXEC_ADDSUB --> ST_NORMALIZE : next cycle
    ST_NORMALIZE --> ST_ROUND : next cycle
    ST_EXEC_MUL --> ST_ROUND : next cycle
    ST_DIV_START --> ST_DIV_WAIT : next cycle
    ST_DIV_WAIT --> ST_ROUND : div_done = '1' (13 cycles)
    ST_ROUND --> ST_PACK : next cycle
    ST_PACK --> ST_DONE : next cycle
    ST_DONE --> ST_IDLE : done_tick = '1', done_reg <= '1'
```

---

## 4. Module-by-Module Viva Explanation

1. **`debouncer.vhd`**: Mechanical pushbuttons bounce for a few milliseconds and are asynchronous to the 100 MHz clock. This module uses a **2-flip-flop synchronizer** to prevent metastability, a counter (10 ms at 100 MHz) to wait until the signal stops bouncing, and a **rising-edge detector** to emit a single 1-clock-cycle pulse per press.
2. **`operand_regs.vhd`**: Holds the two 16-bit operands (`A`, `B`), the 2-bit operation selector (`00`=Add, `01`=Sub, `10`=Mul, `11`=Div), and the last computed result. It also drives a mux that tells the 7-segment display whether to show `A`, `B`, or the result.
3. **`unpack_detect.vhd`**: Splits a 16-bit float into sign (1 bit), exponent (6 bits), and mantissa (9 bits). For normal numbers (`E = 1..62`), it prepends the implicit leading `1` to form a 10-bit significand (`1.M`). Subnormals (`E = 0, M ≠ 0`) are flushed to zero. It also raises `is_zero`, `is_inf`, and `is_nan`.
4. **`exp_compare.vhd`**: Orders the two operands so that `|large| ≥ |small|`, computes `exp_diff = |Ea - Eb|`, and determines whether the operation is an effective addition or subtraction (`sign_a xor (sign_b xor op_sub)`).
5. **`align_shifter.vhd`**: Shifts the smaller operand's mantissa right by `exp_diff` so both operands share the same exponent. Bits shifted out are preserved as **Guard (G)**, **Round (R)**, and **Sticky (S)** (the OR of all bits shifted past R) for accurate rounding.
6. **`mantissa_alu.vhd`**: Performs 14-bit unsigned addition or subtraction on the aligned significands (`10` mantissa bits + `G`, `R`, `S` + 1 carry bit). Outputs `is_zero_res` if exact cancellation occurs.
7. **`normalizer.vhd`**: Restores the `1.M` format after addition/subtraction. If addition carried out (`bit 13 = '1'`), it shifts right by 1 and increments the exponent. Otherwise, it counts leading zeros (LZC), shifts left, and decrements the exponent.
8. **`mantissa_mul.vhd`** *(Phase 2)*: Multiplies the two 10-bit significands into a 20-bit product and computes `exp_a + exp_b - 31`. If the product is ≥ 2.0 (`bit 19 = '1'`), it shifts right by 1 and adds 1 to the exponent while collecting G, R, and S.
9. **`mantissa_div.vhd`** *(Phase 2)*: A multi-cycle (13-iteration) restoring divider that computes `mant_a / mant_b` with G, R, and S bits (sticky is `1` if the final remainder is non-zero). Exponent is `exp_a - exp_b + 31` (minus 1 if the quotient is `< 1.0`).
10. **`rounder.vhd`**: Implements **Round-to-Nearest-Even (RNE)**. It rounds up when `G = '1'` and (`R = '1'` or `S = '1'` or `LSB = '1'`). If rounding overflows `1.111111111` to `10.000000000`, it renormalizes right and increments the exponent.
11. **`packer.vhd`**: Handles final formatting and special cases: `force_nan` outputs canonical `0x7F00`, `exp ≥ 63` overflows to infinity, `exp ≤ 0` underflows to zero, and otherwise packs `{sign, exp(5:0), mant(8:0)}`. Drives `flag_zero`, `flag_inf`, `flag_nan`.
12. **`fpu_fsm.vhd`**: Separates control from data. Sequences the datapath stage enables on `start`, skips directly to `ST_PACK` on special cases (NaN/Inf/Zero), waits for `div_done` during division, and latches `done_flag` on completion.
13. **`fpu_datapath.vhd`**: Instantiates and connects all arithmetic submodules with stage registers so each FSM state completes cleanly within one 10 ns clock cycle (100 MHz).
14. **`fpu_core.vhd`**: Clean wrapper pairing `fpu_fsm` and `fpu_datapath`.
15. **`seven_seg_driver.vhd`**: Time-multiplexes the 8 active-low 7-segment digits at ~1.5 kHz. `AN3..AN0` display the 4-digit hex value and `AN7` displays the current operation (`A`, `S`, `P`, or `d`).
16. **`nexys_a7_top.vhd`**: Top-level module mapping all Nexys A7-100T pins, synchronizing active-low `CPU_RESETN` to a synchronous active-high reset, and instantiating the debouncers, registers, FPU core, and display driver.
