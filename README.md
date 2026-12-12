# Low-Power 16-Bit ALU Using Clock Gating: RTL-to-GDSII

A 16-bit ALU with clock gating, taken from RTL to a verified GDSII layout in SKY130 using only open-source tools. A clock-gated design is compared against an identical baseline without gating.

## Overview

When the enable input `en` is low, a clock-gating cell stops the clock to the registers, so they do not switch while the ALU is idle. This reduces dynamic power. The same ALU is also built without gating (`NO_CLOCK_GATING`) as a baseline, and both go through the same flow so the results are comparable.

```mermaid
flowchart LR
    IN[a, b, op] --> ALU[ALU logic]
    ALU --> REG[Registers on gated clock: result and flags]
    EN[en] --> ICG[Clock gate]
    CLK[clk] --> ICG
    ICG -->|gclk| REG
```

## Interface

| Port | Direction | Width |
|---|---|---|
| `clk` | input | 1 |
| `rst_n` | input | 1 |
| `en` | input | 1 |
| `a` | input | [15:0] |
| `b` | input | [15:0] |
| `op` | input | [3:0] |
| `y` | output | [15:0] |
| `flag_z` | output | 1 |
| `flag_c` | output | 1 |
| `flag_n` | output | 1 |
| `flag_v` | output | 1 |

## Design notes (from the RTL)

```
// alu16_top : low-power 16-bit ALU, 2-stage pipeline, clock gated.
//   stage 1 : a_q/b_q/op_q <= a/b/op
//   stage 2 : y/flags      <= ALU(a_q, b_q, op_q)
// en = pipeline-advance enable. en=0 -> gated clock does not pulse, ALL registers hold,
// and since a_q/b_q/op_q are frozen the ALU logic does not switch either (operand isolation).
// Latency = 2 enabled cycles. Async active-low reset clears every register (flags too).
// flag_n = y[15], flag_z = (y==0); flag_c / flag_v defined in alu16_core.v
// Build variants:
//   default           : ICG clock gating
//   -DNO_CLOCK_GATING : baseline (free-running clk + register enable) for power comparison
```

## Results: clock-gated vs baseline

| Metric | Clock-gated | Baseline (no gating) | Change |
|---|---|---|---|
| Instance count | 786 | 881 | -10.8% |
| Instance area (um2) | 5978.23 | 6632.61 | -9.9% |
| Setup worst slack (ns) | 2.995 | 2.764 | - |
| Hold worst slack (ns) | 0.181 | 0.115 | - |
| Total power, tool estimate (mW) | 0.430 | 0.867 | -50.4% |
| DRC errors (Magic) | 0 | 0 | - |
| DRC errors (KLayout) | 0 | 0 | - |
| LVS errors | 0 | 0 | - |
| Antenna violations | 0 | 0 | - |

Power is an estimate from OpenLane / OpenSTA with default switching activity, not a silicon measurement. Area, timing and sign-off checks come from the same OpenLane flow for both designs.

### Activity-based power (gate-level simulation activity)

```
variant    duty   total_power_W
gated      100    7.60e-04
gated      50     3.90e-04
gated      10     9.38e-05
baseline   100    7.87e-04
baseline   50     5.41e-04
baseline   10     3.43e-04
```

## Verification

| Check | Result |
|---|---|
| RTL simulation (self-checking testbench) | PASS |
| Gate-level simulation of the final netlist | PASS |
| Logic equivalence, RTL vs final netlist (Yosys) | PASS |
| DRC (Magic, KLayout), LVS (Netgen), antenna | 0 violations (table above) |
| Setup / hold timing | positive slack |

Logs are in `results/`.

### Waveform

![Waveform](images/alu16_wave.png)

### Layout

| Clock-gated | Baseline |
|---|---|
| ![Gated layout](images/layout_gated.png) | ![Baseline layout](images/layout_baseline.png) |

## Open-source tool flow

| Step | Tool |
|---|---|
| RTL simulation, waveform | Icarus Verilog, GTKWave |
| Lint | Verilator |
| Synthesis | Yosys (OpenLane 2) |
| Floorplan, placement, CTS, routing | OpenROAD (OpenLane 2) |
| Parasitics and STA | OpenROAD / OpenSTA |
| DRC / LVS | Magic, KLayout / Netgen |
| Equivalence check | Yosys |
| PDK | SKY130A |

## Repository structure

## Reproduce

Requires Icarus Verilog, Verilator, OpenLane 2 with SKY130A. Targets: `make check`, `make gls`, `make lec`, `make lint`, `make pnr`, `make pnr_base`, `make power`, `make signoff`, `make sim`, `make sim_base`, `make sta`, `make wave`.

## Scope and limitations

- Clock gating only. Power gating, UPF, multi-voltage design and DFT are not part of this project.
- Power numbers are tool estimates, not measurements.
