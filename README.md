# 16-bit Floating-Point Calculator (VHDL / Nexys A7-100T)

A synthesizable 16-bit floating-point calculator in VHDL targeting the **Digilent Nexys A7-100T** (`xc7a100tcsg324-1`) using **Vivado 2018.2**. Built for AI272.

> **Verification Status**: Verified by Vivado XSim simulation, synthesis, and implementation (timing met at 100 MHz: WNS = `+2.308 ns`, WHS = `+0.147 ns`, 0 inferred latches, 0 critical warnings); **not tested on physical hardware**.

## Features
- **Custom 16-bit Floating-Point Format** (excess-31 bias):
  - `1` sign bit (`[15]`)
  - `6` exponent bits (`[14:9]`), normal range `e = 1..62`
  - `9` mantissa bits (`[8:0]`), implicit leading `1`
  - Normal value: `±1.mmmmmmmmm × 2^(e-31)`
  - Subnormal inputs treated as zero
  - Overflow → `±Infinity` (`0x7E00` / `0xFE00`), Underflow → `±Zero` (`0x0000` / `0x8000`)
  - Canonical NaN = `0x7F00`
- **Operations**:
  - `A` (`00`): Addition
  - `S` (`01`): Subtraction
  - `P` (`10`): Multiplication
  - `d` (`11`): Division (13-cycle restoring divider)
- **Rounding**: Round-to-Nearest-Even (RNE) using Guard, Round, and Sticky (GRS) bits.
- **Hardware Architecture**:
  - Separate FSM controller (`fpu_fsm.vhd`) and datapath (`fpu_datapath.vhd`)
  - Single 100 MHz clock, synchronous reset, debounced buttons with one-pulse detection
  - Zero inferred latches

## Repository Structure
- `src/` — Synthesizable VHDL modules
- `tb/` — Self-checking VHDL testbenches for every module and top level
- `constraints/` — `nexys_a7_100t.xdc` (official Digilent master XDC pin names)
- `scripts/` — `build_project.tcl` to recreate the Vivado project, run synth/impl, and generate the bitstream
- `docs/` — Block/FSM diagrams and viva study notes (`architecture_and_viva_notes.md`)

## Hardware Interface (Nexys A7-100T)
| Control | Function |
|---|---|
| `SW15..SW0` | 16-bit floating-point operand input |
| `BTNL` | Load operand **A** (display shows `A`) |
| `BTNR` | Load operand **B** (display shows `B`) |
| `BTNU` | Cycle operation (`A` → `S` → `P` → `d`) |
| `BTNC` | Start calculation |
| `CPU_RESETN` | Reset (active low) |
| `AN3..AN0` | Current value or result in hex |
| `AN7` | Current operation (`A`, `S`, `P`, `d`) |
| `LED0` | `done` |
| `LED1` | `zero` |
| `LED2` | `infinity` |
| `LED3` | `NaN` |

## Simulation Demo Steps (Vivado XSim)
From the repository root (PowerShell, adjust the Vivado path if needed):
```powershell
$X = "D:\Xilinx\Vivado\2018.2\bin"

# 1. Compile all design sources and testbenches
& "$X\xvhdl.bat" src\*.vhd tb\*.vhd

# 2. Run FPU core self-checking testbench (Phase 1 & Phase 2 vectors)
& "$X\xelab.bat" tb_fpu_core -s tb_fpu_core_sim
& "$X\xsim.bat" tb_fpu_core_sim -R

# 3. Run top-level hardware interface testbench (buttons, switches, 7-seg, LEDs)
& "$X\xelab.bat" tb_nexys_a7_top -s tb_nexys_a7_top_sim
& "$X\xsim.bat" tb_nexys_a7_top_sim -R
```
Both testbenches should exit with `Note: PASS: ... all checks passed!`.

## Build & Bitstream Generation
From the repository root:
```powershell
vivado -mode batch -source scripts/build_project.tcl
```
This recreates `vivado_proj/`, runs synthesis and implementation, writes timing/utilization/DRC reports, and generates:
`vivado_proj/fpu_calc.runs/impl_1/nexys_a7_top.bit`

## Programming the Board
1. Connect the Nexys A7-100T via USB and power it on.
2. Open Vivado → **Hardware Manager** → **Open Target** → **Auto Connect**.
3. Click **Program Device** and select `vivado_proj/fpu_calc.runs/impl_1/nexys_a7_top.bit`.

## Quick Demo Steps
1. **1.5 + 1.5 = 3.0**:
   - Set `SW = 0x3F00`, press `BTNL` (A = 1.5)
   - Keep `SW = 0x3F00`, press `BTNR` (B = 1.5)
   - Ensure `AN7` shows `A`, press `BTNC` → Display shows **`4100`**, `LED0` (done) = ON
2. **3.0 − 1.0 = 2.0**:
   - Press `BTNU` until `AN7` shows `S`
   - Set `SW = 0x4100`, press `BTNL`
   - Set `SW = 0x3E00`, press `BTNR`
   - Press `BTNC` → Display shows **`4000`**
3. **1.0 − 1.0 = 0.0**:
   - Set `SW = 0x3E00`, press `BTNL`, press `BTNR`, press `BTNC` → **`0000`**, `LED1` (zero) = ON
4. **+Inf − +Inf = NaN**:
   - Set `SW = 0x7E00`, press `BTNL`, press `BTNR`, press `BTNC` → **`7F00`**, `LED3` (NaN) = ON
5. **2.0 × 3.0 = 6.0**:
   - Press `BTNU` until `AN7` shows `P`
   - Set `SW = 0x4000`, press `BTNL`
   - Set `SW = 0x4100`, press `BTNR`
   - Press `BTNC` → Display shows **`4300`**

## Documentation
See [docs/architecture_and_viva_notes.md](docs/architecture_and_viva_notes.md) for the block diagram, FSM state diagram, and module-by-module viva explanations.
