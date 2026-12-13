import cocotb
from cocotb.triggers import Timer
from cocotb.clock import Clock
import numpy as np

CLOCK_FREQUENCY = 50e+06                    # 50 MHz
CLOCK_PERIOD    = (1/CLOCK_FREQUENCY)*1e+09 # 20 ns

NUM_ADC         = 4
SAMPLE_WIDTH    = 8

@cocotb.test()
async def test_tt_um_ti_tbadc_cal(dut):
    Clock(dut.clk, CLOCK_PERIOD, unit="ns").start()

    dut.rst_n.value = 0
    dut.uio_in[0].value = 0
    dut.uio_in[1].value = 0
    dut.uio_in[2].value = 1
    dut.ui_in.value = 0
    await Timer((5*CLOCK_PERIOD)-1, unit="ns")
    dut.rst_n.value = 1
    await Timer((50*CLOCK_PERIOD), unit="ns")
    await Timer((1*CLOCK_PERIOD/2), unit="ns")
    dut.ui_in.value = np.random.randint(0,(2**SAMPLE_WIDTH)-1)
    dut.uio_in[1].value = 1
    for adc in range(3*NUM_ADC):
        await Timer((1*CLOCK_PERIOD), unit="ns")
        dut.uio_in[0].value = 1
        await Timer((1*CLOCK_PERIOD), unit="ns")
        dut.uio_in[0].value = 0
        dut.ui_in.value = np.random.randint(0,(2**SAMPLE_WIDTH)-1)
        dut.uio_in[1].value = np.random.randint(0,2)
    await Timer((50*CLOCK_PERIOD), unit="ns")
