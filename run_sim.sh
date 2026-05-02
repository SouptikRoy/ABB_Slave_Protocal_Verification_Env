#!/bin/bash
#==============================================================================
# File    : run_sim.sh
# Project : APB Slave Verification
# Usage   : ./sim/scripts/run_sim.sh [questa|vcs|xsim]
#==============================================================================

set -e

TOOL=${1:-xsim}
TOP=apb_tb
WAVES_DIR=sim/waves
mkdir -p $WAVES_DIR

echo "============================================"
echo " APB Slave Verification — Simulation Runner"
echo " Tool : $TOOL"
echo "============================================"

case $TOOL in

  #------------------------------------------------------------
  # Vivado xsim (matches your current setup)
  #------------------------------------------------------------
  xsim)
    echo "[INFO] Compiling with xvlog..."
    xvlog --sv \
      rtl/apb_slave.sv \
      tb/apb_if.sv \
      tb/apb_transaction.sv \
      tb/apb_driver.sv \
      tb/apb_monitor.sv \
      tb/apb_scoreboard.sv \
      tb/apb_tb.sv

    echo "[INFO] Elaborating..."
    xelab -debug all $TOP -s ${TOP}_sim

    echo "[INFO] Running simulation..."
    xsim ${TOP}_sim --runall --log $WAVES_DIR/sim.log
    ;;

  #------------------------------------------------------------
  # Mentor Questa / ModelSim
  #------------------------------------------------------------
  questa|modelsim)
    echo "[INFO] Compiling with vlog..."
    vlib work
    vmap work work
    vlog -sv \
      +cover=bcefst \
      rtl/apb_slave.sv \
      tb/apb_if.sv \
      tb/apb_transaction.sv \
      tb/apb_driver.sv \
      tb/apb_monitor.sv \
      tb/apb_scoreboard.sv \
      tb/apb_tb.sv

    echo "[INFO] Running simulation..."
    vsim -coverage -sv_seed random \
         -do "run -all; coverage save $WAVES_DIR/cov.ucdb; quit" \
         $TOP | tee $WAVES_DIR/sim.log
    ;;

  #------------------------------------------------------------
  # Synopsys VCS
  #------------------------------------------------------------
  vcs)
    echo "[INFO] Compiling with VCS..."
    vcs -full64 -sverilog -debug_all \
      +define+WAVES \
      +cover=bcefs \
      rtl/apb_slave.sv \
      tb/apb_if.sv \
      tb/apb_transaction.sv \
      tb/apb_driver.sv \
      tb/apb_monitor.sv \
      tb/apb_scoreboard.sv \
      tb/apb_tb.sv \
      -o ${TOP}_sim

    echo "[INFO] Running simulation..."
    ./${TOP}_sim +ntb_random_seed_automatic \
      -cm line+cond+fsm+branch+tgl \
      | tee $WAVES_DIR/sim.log
    ;;

  *)
    echo "[ERROR] Unknown tool: $TOOL. Use: questa | vcs | xsim"
    exit 1
    ;;
esac

echo ""
echo "[DONE] Simulation complete. Check $WAVES_DIR/sim.log"
