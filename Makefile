#==============================================================================
# Makefile — APB Slave Verification
# Usage:
#   make sim          → run with xsim (default)
#   make sim TOOL=questa
#   make sim TOOL=vcs
#   make clean
#   make help
#==============================================================================

TOOL    ?= xsim
TOP     ?= apb_tb
WAVES   := sim/waves
LOG     := $(WAVES)/sim.log

RTL_SRC := rtl/apb_slave.sv
TB_SRC  := tb/apb_if.sv \
            tb/apb_transaction.sv \
            tb/apb_driver.sv \
            tb/apb_monitor.sv \
            tb/apb_scoreboard.sv \
            tb/apb_tb.sv

.PHONY: all sim clean help waves

all: sim

sim:
	@mkdir -p $(WAVES)
	@bash sim/scripts/run_sim.sh $(TOOL) | tee $(LOG)
	@echo ""
	@grep -E "(PASS|FAIL|STATUS|Coverage)" $(LOG) || true

waves:
	@echo "[INFO] Opening waveform..."
	@gtkwave $(WAVES)/apb_tb.vcd &

clean:
	@echo "[INFO] Cleaning simulation artifacts..."
	@rm -rf xsim.dir *.pb *.wdb *.jou *.log
	@rm -rf work transcript vsim.wlf
	@rm -rf csrc simv* *.vpd *.vcd
	@rm -rf $(WAVES)
	@echo "[INFO] Clean complete."

help:
	@echo ""
	@echo "  APB Slave Verification Makefile"
	@echo "  ================================"
	@echo "  make sim            Run simulation (default: xsim)"
	@echo "  make sim TOOL=questa  Run with Questa"
	@echo "  make sim TOOL=vcs     Run with VCS"
	@echo "  make waves          Open GTKWave"
	@echo "  make clean          Remove sim artifacts"
	@echo ""
