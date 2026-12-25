# SPDX-FileCopyrightText: 2026 Kari Vierimaa, Kempele, Finland
# Minimal cocotb testbench for poc-sv fifo_Stage (STAGES = 1, DATA_BITS = 8).

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, Timer


@cocotb.test()
async def test_fifo_stage_backpressure(dut):
    """Verify ordering and Valid/DataOut hold under backpressure."""
    cocotb.start_soon(Clock(dut.Clock, 10, unit="ns").start())

    dut.Reset.value = 1
    dut.Put.value = 0
    dut.Got.value = 0
    dut.DataIn.value = 0
    for _ in range(2):
        await RisingEdge(dut.Clock)
    assert dut.Valid.value == 0 and dut.Full.value == 0

    dut.Reset.value = 0
    await RisingEdge(dut.Clock)

    # Push two beats while downstream stalls (Got=0) to fill the 2-slot stage.
    payload = [0xA5, 0x3C]
    for word in payload:
        dut.Put.value = 1
        dut.DataIn.value = word
        await RisingEdge(dut.Clock)
    dut.Put.value = 0
    await RisingEdge(dut.Clock)

    assert dut.Valid.value == 1, "stage must report Valid"
    assert dut.Full.value == 1, "2-slot stage must report Full"
    assert int(dut.DataOut.value) == payload[0]

    # Hold Got=0 for another cycle: DataOut and Valid must remain stable.
    await RisingEdge(dut.Clock)
    assert dut.Valid.value == 1
    assert int(dut.DataOut.value) == payload[0]

    # Drain both beats in order (Timer lets NBA updates settle after RisingEdge).
    dut.Got.value = 1
    await RisingEdge(dut.Clock)
    await Timer(1, unit="ns")
    assert dut.Valid.value == 1
    assert int(dut.DataOut.value) == payload[1]

    await RisingEdge(dut.Clock)
    await Timer(1, unit="ns")
    dut.Got.value = 0
    assert dut.Valid.value == 0 and dut.Full.value == 0
