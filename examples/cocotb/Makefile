# SPDX-FileCopyrightText: 2026 Kari Vierimaa, Kempele, Finland
#
# Ancillary repository file (not Covered Source). RTL is under Apache-2.0; see NOTICE.
# Minimal cocotb example for fifo_Stage (Verilator backend).

SIM ?= verilator
TOPLEVEL_LANG = verilog

PWD := $(shell pwd)
ROOT := $(abspath $(PWD)/../..)

VERILOG_SOURCES = \
	$(ROOT)/src/fifo/fifo_Stage.sv

TOPLEVEL = fifo_Stage
COCOTB_TEST_MODULES = test_fifo_stage

COMPILE_ARGS += -Wno-DECLFILENAME -Wno-MULTITOP -GDATA_BITS=8 -GSTAGES=1 -GLIGHT_WEIGHT=0

include $(shell cocotb-config --makefiles)/Makefile.sim
