.RECIPEPREFIX := >
SHELL      := /bin/bash
.SHELLFLAGS := -o pipefail -c

PDK        ?= sky130A
PDK_ROOT   ?= $(shell if [ -d "$(HOME)/.volare/$(PDK)/libs.ref/sky130_fd_sc_hd" ]; then echo "$(HOME)/.volare"; else p=$$(find "$(HOME)/.volare" "$(HOME)/.ciel" -maxdepth 6 -type d -name "$(PDK)" 2>/dev/null | head -1); if [ -n "$$p" ]; then dirname "$$p"; else echo "$(HOME)/.volare"; fi; fi)
SCL        := $(PDK_ROOT)/$(PDK)/libs.ref/sky130_fd_sc_hd
LIB_TT     := $(SCL)/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
RUN        ?= gated
LEC_DEF    := $(if $(filter baseline,$(RUN)),-DNO_CLOCK_GATING,)
FINAL      := openlane/runs/$(RUN)/final
NETLIST    := $(FINAL)/nl/alu16_top.nl.v
RTL        := rtl/alu16_top.v rtl/alu16_core.v rtl/clock_gate.v

.PHONY: all lint sim sim_base wave pnr pnr_base check gls lec sta power signoff clean

all: lint sim sim_base wave

lint:
> verilator --lint-only -Wall -Wno-fatal --top-module alu16_top $(RTL) models/sky130_icg_sim_model.v

sim:
> mkdir -p build
> iverilog -g2012 -DRTL_CHECKS -s tb_alu16 -o build/sim_rtl.vvp $(RTL) models/sky130_icg_sim_model.v tb/tb_alu16.v
> vvp build/sim_rtl.vvp | tee build/sim_rtl.log
> grep -q TB_PASS build/sim_rtl.log

sim_base:
> mkdir -p build
> iverilog -g2012 -DRTL_CHECKS -DNO_CLOCK_GATING -s tb_alu16 -o build/sim_base.vvp $(RTL) models/sky130_icg_sim_model.v tb/tb_alu16.v
> vvp build/sim_base.vvp | tee build/sim_base.log
> grep -q TB_PASS build/sim_base.log

wave:
> mkdir -p build
> iverilog -g2012 -s tb_wave -o build/sim_wave.vvp $(RTL) models/sky130_icg_sim_model.v tb/tb_wave.v
> vvp build/sim_wave.vvp
> /usr/bin/python3 scripts/plot_wave.py build/alu16_wave.vcd build/alu16_wave.png

pnr:
> cd openlane && openlane --run-tag gated config.json

pnr_base:
> cd openlane && openlane --run-tag baseline config_baseline.json

check:
> python3 scripts/check_metrics.py $(FINAL)/metrics.json

gls:
> mkdir -p build
> iverilog -g2012 -DFUNCTIONAL '-DUNIT_DELAY=#1' -s tb_alu16 -o build/gls.vvp $(SCL)/verilog/primitives.v $(SCL)/verilog/sky130_fd_sc_hd.v $(NETLIST) tb/tb_alu16.v
> vvp build/gls.vvp +NRAND=3000 | tee build/gls.log
> grep -q TB_PASS build/gls.log

lec:
> mkdir -p build
> sed -e 's|@LIB@|$(LIB_TT)|' -e 's|@NETLIST@|$(NETLIST)|' -e 's|@DEFINES@|$(LEC_DEF)|' lec/lec.ys > build/lec_$(RUN).ys
> yosys -s build/lec_$(RUN).ys | tee build/lec_$(RUN).log

sta:
> PDK_ROOT=$(PDK_ROOT) RUN=$(RUN) bash scripts/sta_all.sh

power:
> PDK_ROOT=$(PDK_ROOT) bash scripts/power_compare.sh

signoff: check gls lec sta

clean:
> rm -rf build/* openlane/runs
