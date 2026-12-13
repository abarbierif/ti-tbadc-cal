import cocotb
from cocotb.triggers import Timer
from cocotb.clock import Clock
import numpy as np

CLOCK_FREQUENCY = 50e+06                    # 50 MHz
CLOCK_PERIOD    = (1/CLOCK_FREQUENCY)*1e+09 # 20 ns
NUM_ADC         = 8

@cocotb.test()
async def test_frame_buffer_o(dut):
    # two clock options
    #cocotb.start_soon(clock_generator(dut.clk))
    Clock(dut.clk, CLOCK_PERIOD, unit="ns").start()

    dut.rst.value = 1
    dut.read.value = 0
    dut.ivalid.value = 0
    dut.iready.value = 0
    dut.din.value = [0] * NUM_ADC
    await Timer((5*CLOCK_PERIOD)-1, unit="ns")
    dut.rst.value = 0
    await Timer((50*CLOCK_PERIOD), unit="ns")
    await Timer((1*CLOCK_PERIOD/2), unit="ns")
    for i in range(NUM_ADC):
        dut.din[i].value = np.random.randint(0, 2**NUM_ADC)
    dut.ivalid.value = 1
    await Timer((2*CLOCK_PERIOD), unit="ns")
    dut.ivalid.value = 0
    for adc in range(3*NUM_ADC):
        await Timer((1*CLOCK_PERIOD), unit="ns")
        dut.read.value = 1
        await Timer((1*CLOCK_PERIOD), unit="ns")
        dut.read.value = 0
        dut.iready.value = np.random.randint(0,2)
    await Timer((50*CLOCK_PERIOD), unit="ns")
