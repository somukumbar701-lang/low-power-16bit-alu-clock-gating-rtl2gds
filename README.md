# RTL-to-GDSII Design and Physical Implementation of a Low-Power 16-Bit ALU Using Clock Gating

Complete RTL-to-GDSII design, verification, and physical comparison of a **Clock-Gated 16-Bit ALU** (using the native SkyWater 130nm Integrated Clock Gating cell `sky130_fd_sc_hd__dlclkp_1`) against a **Conventional Ungated Baseline ALU** using open-source EDA tools (**Icarus Verilog, Verilator, Yosys, OpenLane 2, OpenROAD, OpenSTA, Magic, KLayout, Netgen**) and the **Sky130A PDK**.

---

## 1. Objectives

1. Design a 16-bit Arithmetic Logic Unit (ALU) supporting addition, subtraction, AND, OR, XOR, and extended logical/shift/comparison operations.
2. Implement glitch-free clock gating using a dedicated Sky130 Integrated Clock Gating (ICG) cell (`sky130_fd_sc_hd__dlclkp_1`) to block unnecessary clock switching in sequential registers and achieve operand isolation.
3. Develop both **conventional (ungated)** and **clock-gated** RTL designs in Verilog HDL.
4. Verify functional correctness across RTL, baseline, and post-P&R gate-level simulations (GLS), plus formal Logic Equivalence Checking (LEC).
5. Synthesize and implement both designs through full RTL-to-GDSII flow (`15.0 ns` / `66.7 MHz` signoff) and compare standard-cell area, power consumption across enable duty cycles, and multi-corner timing.
6. Generate final GDSII layouts and pass all physical verification checks (**Magic DRC = 0, KLayout DRC = 0, Netgen LVS = 0, Antenna = 0**).

---

## 2. Architecture

### Primary RTL-to-GDSII Design (`rtl/`)
* **[`alu16_top.v`](rtl/alu16_top.v)**: 2-stage pipelined 16-bit ALU with asynchronous active-low reset (`rst_n`) and pipeline-advance enable (`en`):
  * **Stage 1**: Input registers (`a_q`, `b_q`, `op_q`) capture `a`, `b`, `op` on `posedge gclk`.
  * **Stage 2**: Output registers (`y`, `flag_z`, `flag_c`, `flag_n`, `flag_v`) capture the result from `alu16_core`.
  * **Clock-Gated Mode (default)**: `clock_gate` instantiates `sky130_fd_sc_hd__dlclkp_1` (negative-level transparent latch + AND gate). When `en = 0`, `gclk` stops pulsing, freezing all 55 flip-flops and isolating `alu16_core` inputs so neither sequential nor combinational logic switches.
  * **Conventional Baseline Mode (`-DNO_CLOCK_GATING`)**: Clock `clk` runs continuously to every flip-flop and `en` controls a data-path feedback mux (`adv = en`).
* **[`alu16_core.v`](rtl/alu16_core.v)**: Combinational 16-operation ALU (`ADD`, `SUB`, `AND`, `OR`, `XOR`, `NOT`, `NAND`, `NOR`, `SLL`, `SRL`, `SRA`, `INC`, `DEC`, `PASS`, `SLT`, `SLTU`) sharing a single adder/subtractor.
* **[`clock_gate.v`](rtl/clock_gate.v)**: Wrapper around `sky130_fd_sc_hd__dlclkp_1` (paired with [`models/sky130_icg_sim_model.v`](models/sky130_icg_sim_model.v) for RTL simulation/lint only).

### Standalone Single-Module Variant (`standalone_alu16_cg/`)
* **[`standalone_alu16_cg/alu16.v`](standalone_alu16_cg/alu16.v)** + **[`tb_alu16.v`](standalone_alu16_cg/tb_alu16.v)** + **[`constraints.sdc`](standalone_alu16_cg/constraints.sdc)**: Compact 8-operation 16-bit ALU supporting three compile modes: default behavioral ICG, `-DUSE_SKY130_ICG`, and `-DNO_GATING` baseline.

---

## 3. Functional Verification & Easy-to-Explain Waveforms

| Verification Stage | Scope | Result |
|---|---|---|
| **Verilator Lint** | `alu16_top`, `alu16_core`, `clock_gate` | Clean (0 errors) |
| **RTL Simulation (Clock-Gated)** | 16 ops × 14×14 corners + glitch injection + async reset + 20,000 random cycles | **`TB_PASS : 23669 cycles checked, 0 errors`** (`18460/18460` gated pulses matched) |
| **RTL Simulation (Baseline)** | Same 23,669-cycle self-checking suite (`-DNO_CLOCK_GATING`) | **`TB_PASS : 23669 cycles checked, 0 errors`** |
| **Post-P&R Gate-Level Sim (GLS)** | Final routed Sky130 netlists (`UNIT_DELAY=#1`, 3,000 random + directed/glitch/reset) | **`TB_PASS : 6669 cycles checked, 0 errors`** (both gated & baseline) |
| **Yosys Logic Equivalence (LEC)** | RTL Gold vs. Final Routed Gate Netlist (`lec/lec.ys`) | **`25/25` `$equiv` cells proven (`0` unproven)** |
| **Standalone `alu16_cg` Sim** | 8 ops + clock-gating hold (`sim_cg` & `sim_base`) | **`RESULT: ALL TESTS PASSED`** (`4/17` pulses blocked) |

### Waveform Walkthrough (`tb/tb_wave.v`)
![Clock-Gated 16-Bit ALU Waveform](images/alu16_wave.png)

1. **0–20 ns (`Reset`)**: `rst_n = 0` clears `y = 0000`, `flag_z = 0`, `flag_c = 0` asynchronously even while `en = 0` and `gclk = 0`.
2. **20–100 ns (`Active ALU Ops`)**: `en = 1` enables `dlclkp_1`, so `gclk` pulses in sync with `clk`. Outputs update cleanly for `ADD` (`0035`), `SUB` (`0030`), `AND` (`00F0`), `OR` (`F00F`), `XOR` (`5555`), and `ADD FFFF+0001` (`0000`, `flag_z=1`, `flag_c=1`).
3. **100–140 ns (`Clock Gated`)**: `en = 0` forces `gclk` flat `0`. Even while `op`, `a`, and `b` keep changing (`1111+2222`, `DEAD^BEEF`, `9999-1111`, `CAFE&BABE`) and a positive glitch occurs on `en` (~117–119 ns while `clk = 1`), the negative-level latch blocks the glitch, `gclk` stays `0`, and `y` holds `0000` with zero register switching.
4. **140–169 ns (`Re-enabled`)**: `en = 1` restores `gclk`, and `ADD 1234 + 1111` updates `y = 2345` at `155 ns`.

---

## 4. Physical Implementation & Comparison (OpenLane 2 + Sky130A, 15 ns Target)

### Area, Timing & Signoff Comparison
| Metric | Conventional Baseline | Clock-Gated (ICG) | Improvement |
|---|---:|---:|---:|
| **Standard-Cell Count** | `881` | `786` | **−10.8%** (`−95` cells) |
| **Standard-Cell Area** | `6632.61 µm²` | `5978.23 µm²` | **−9.9%** (`−654.38 µm²`) |
| **Core Area / Die Area** | `15202.1` / `19812.8 µm²` | `13880.8` / `18318.0 µm²` | **−8.7% / −7.5%** |
| **Worst Setup Slack (`ss_100C_1v60`)** | `+2.764 ns` | `+2.995 ns` | **+0.231 ns** (`+8.4%`) |
| **Typical Setup Slack (`tt_025C_1v80`)** | `+8.277 ns` | `+9.411 ns` | **+1.134 ns** |
| **Fast Setup Slack (`ff_n40C_1v95`)** | `+9.848 ns` | `+11.591 ns` | **+1.743 ns** |
| **Worst Hold Slack (`ff_n40C_1v95`)** | `+0.115 ns` | `+0.181 ns` | **+0.066 ns** |
| **Magic DRC / KLayout DRC / LVS / Antenna** | `0 / 0 / 0 / 0` | `0 / 0 / 0 / 0` | **100% Signoff Clean** |

### Activity-Based Power Comparison (OpenSTA `read_vcd` + Post-P&R SPEF, 5000 cycles @ 15 ns, `tt_025C_1v80`)
| Enable Duty Cycle | Power Group | Conventional Baseline | Clock-Gated (ICG) | Power Reduction |
|---|---|---:|---:|---:|
| **100% active** | **Total** | `787 µW` | `760 µW` | **−3.4%** |
| **50% active** | **Total** | `541 µW` | `390 µW` | **−27.9%** |
| | ↳ Clock network | `128 µW` | `73.5 µW` | **−42.6%** |
| | ↳ Sequential | `220 µW` | `148 µW` | **−32.7%** |
| | ↳ Combinational | `193 µW` | `169 µW` | **−12.4%** |
| **10% active** | **Total** | `343 µW` | `93.8 µW` | **−72.7%** |
| | ↳ Clock network | `128 µW` | `16.1 µW` | **−87.4%** |
| | ↳ Sequential | `163 µW` | `32.0 µW` | **−80.4%** |
| | ↳ Combinational | `52.3 µW` | `45.7 µW` | **−12.6%** |

* **OpenROAD Default Signoff Power (`metrics.json` `power__total`)**: `867.38 µW` → `429.95 µW` (**−50.4%**).

---

## 5. Final GDSII Layouts (Sky130A)

| Clock-Gated (`alu16_top_gated.gds`) | Conventional Baseline (`alu16_top_baseline.gds`) |
|---|---|
| ![Gated Layout](images/layout_gated.png) | ![Baseline Layout](images/layout_baseline.png) |

---

## 6. Repository Contents
* `rtl/`, `models/`, `constraints/`, `openlane/`, `tb/`, `lec/`, `sta/`, `power/`, `scripts/`, `Makefile` — Complete parameterized RTL-to-GDSII project (`alu16_clkgate`).
* `standalone_alu16_cg/` — Self-contained 8-op single-file ALU (`alu16.v`, `tb_alu16.v`, `constraints.sdc`).
* `images/` — Annotated waveform PNG and KLayout GDSII renders.
* `results/` — Signoff GDSII files, final netlists, `metrics_*.json`, `power_summary.txt`, and verification logs.

---

## 7. Reproduce
```bash
# Inside the OpenLane2 Nix shell:
make all                  # Verilator lint, 23,669-cycle RTL & baseline sims, waveform PNG
make pnr                  # OpenLane2 RTL-to-GDSII (clock-gated)
make pnr_base             # OpenLane2 RTL-to-GDSII (conventional baseline)
make signoff RUN=gated    # Metrics gate, GLS (UNIT_DELAY=#1), Yosys LEC, 3-corner STA
make power                # Activity-based VCD power comparison at 100%, 50%, 10% duty

# Standalone single-module simulation:
cd standalone_alu16_cg
iverilog -g2005 -Wall -o sim_cg alu16.v tb_alu16.v && vvp sim_cg
iverilog -g2005 -Wall -DNO_GATING -o sim_base alu16.v tb_alu16.v && vvp sim_base
```
