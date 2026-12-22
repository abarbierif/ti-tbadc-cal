"""Closed-loop cocotb top-level testbench for tt_um_ti_tbadc_cal.

Interacts strictly through Tiny Tapeout pins (ui_in, uo_out, uio_in, uio_out, uio_oe),
modeling the 4-channel 8-bit TI-ADC with gain, offset, and timing-skew mismatches,
3 external Variable Delay Lines (VDLs), and the external MCU read/write protocol.
"""

import math
import os
from pathlib import Path

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, Timer
import numpy as np

NUM_ADC = 4
SAMPLE_WIDTH = 8
VDL_W = 8
VDL_MID = 128

CLOCK_PERIOD_NS = 40  # 25 MHz (matches constraints.sdc)
TS_PS = 1000.0        # 1 GS/s overall ADC sample rate
FREQ = 0.137          # fin / fs (137 MHz, odd Nyquist)
AMP = 0.80 * 127.0    # 80% full scale
VDL_STEP_PS = 0.5     # 0.5 ps per VDL LSB

WIN_FRAMES = 1024
N_AVG_WIN = 10
MAX_CYCLES = 2_000_000

GAIN_CH = (0.976, 1.024, 0.990, 1.012)
OFFS_CH = (-3.6, 3.8, 1.3, -4.0)
SKEW_PS = (5.0, 20.0, -9.0, 23.0)  # rel to ch0: {0, +15, -14, +18} ps


_UNIT_KEY = "unit" if int(cocotb.__version__.split(".")[0]) >= 2 else "units"


def _make_clock(sig, period_ns: int):
    return Clock(sig, period_ns, **{_UNIT_KEY: "ns"})


def _timer_ns(ns: float):
    return Timer(ns, **{_UNIT_KEY: "ns"})


def _quantize_s8_u8(val: float) -> int:
    q = math.floor(val + 0.5)
    if q > 127:
        q = 127
    elif q < -128:
        q = -128
    return q & 0xFF


def _u8_to_s8(val: int) -> int:
    val &= 0xFF
    return val - 256 if (val & 0x80) else val


def _vdl_delay_ps(ch: int, vdl_code_ext: list[int]) -> float:
    if ch == 0:
        return 0.0
    return (vdl_code_ext[ch - 1] - VDL_MID) * VDL_STEP_PS


def _blackman_harris_window(n: int) -> np.ndarray:
    a0, a1, a2, a3 = 0.35875, 0.48829, 0.14128, 0.01168
    k = 2.0 * np.pi * np.arange(n, dtype=np.float64) / float(n)
    return a0 - a1 * np.cos(k) + a2 * np.cos(2.0 * k) - a3 * np.cos(3.0 * k)


def compute_sndr_sfdr_enob(samples: np.ndarray, fs: float, f_in: float):
    """Compute (sndr_db, sfdr_dbc, enob) and (freqs, mag_dbfs) using pure NumPy."""
    y = np.asarray(samples, dtype=np.float64)
    n = len(y)
    phase = 2.0 * np.pi * f_in * np.arange(n, dtype=np.float64) / fs
    basis = np.column_stack((np.sin(phase), np.cos(phase), np.ones(n, dtype=np.float64)))
    coef = np.linalg.lstsq(basis, y, rcond=None)[0]
    residual = y - basis @ coef

    sig_power = float(np.sum(coef[:2] ** 2) / 2.0)
    err_power = float(np.mean(residual**2))
    sndr_db = float(10.0 * np.log10(sig_power / max(err_power, 1e-24)))

    win = _blackman_harris_window(n)
    win_sum = float(np.sum(win))
    spur = np.sqrt(2.0) * np.abs(np.fft.rfft(residual * win)) / win_sum
    spur[0] = 0.0
    if n % 2 == 0:
        spur[-1] /= np.sqrt(2.0)
    sfdr_dbc = float(10.0 * np.log10(sig_power / max(float(np.max(spur) ** 2), 1e-24)))
    enob = (sndr_db - 1.76) / 6.02

    amp = np.abs(np.fft.rfft(y * win)) * 2.0 / win_sum
    amp[0] *= 0.5
    if n % 2 == 0:
        amp[-1] *= 0.5
    freqs = np.fft.rfftfreq(n, 1.0 / fs)
    mag_dbfs = 20.0 * np.log10(np.maximum(amp, 1e-12))
    return (sndr_db, sfdr_dbc, float(enob)), (freqs, mag_dbfs)


def _save_plot(plot_path: str, freqs: np.ndarray, p_raw: np.ndarray, p_cal: np.ndarray, skew_hist: np.ndarray) -> bool:
    try:
        import matplotlib
        matplotlib.use("Agg")
        import matplotlib.pyplot as plt
    except ImportError:
        return False

    fig, (ax1, ax2) = plt.subplots(2, 1, figsize=(10, 7))
    ax1.plot(freqs / 1e6, p_raw, label="Sin calibrar", alpha=0.75, linewidth=0.9)
    ax1.plot(freqs / 1e6, p_cal, label="Calibrado (G+O+Skew)", alpha=0.9, linewidth=0.9)
    ax1.set_title("Espectro FFT (tt_um_ti_tbadc_cal, 4 canales TI-ADC)")
    ax1.set_xlabel("Frecuencia (MHz)")
    ax1.set_ylabel("Magnitud (dBFS)")
    ax1.set_ylim(-100, 5)
    ax1.grid(True, alpha=0.3)
    ax1.legend()

    wins = np.arange(1, len(skew_hist) + 1)
    for ch in range(skew_hist.shape[1]):
        ax2.plot(wins, skew_hist[:, ch], label=f"ch{ch + 1}", linewidth=1.1)
    ax2.axhline(0.0, color="k", linestyle="--", linewidth=0.8)
    ax2.set_title("Convergencia de timing skew relativo respecto a ch0")
    ax2.set_xlabel("Ventana de calibración")
    ax2.set_ylabel("Skew residual (ps)")
    ax2.grid(True, alpha=0.3)
    ax2.legend()

    fig.tight_layout()
    out = Path(plot_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(out, dpi=150)
    plt.close(fig)
    return True


@cocotb.test()
async def test_reset_and_pinout(dut):
    """Phase 1: Verify reset state, uio_oe direction, and post-reset in_ready."""
    cocotb.start_soon(_make_clock(dut.clk, CLOCK_PERIOD_NS).start())

    dut.ena.value = 1
    dut.rst_n.value = 0
    dut.ui_in.value = 0
    dut.uio_in.value = 0

    for _ in range(4):
        await RisingEdge(dut.clk)
    await _timer_ns(1)

    uio_oe = int(dut.uio_oe.value)
    assert uio_oe == 0b1111_0000, f"uio_oe = {uio_oe:08b} (expected 11110000)"

    uout = int(dut.uio_out.value)
    assert (uout & 0b1110_1111) == 0, f"Unexpected uio_out during reset: {uout:08b}"

    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    for _ in range(2):
        await RisingEdge(dut.clk)
    await _timer_ns(1)

    uout = int(dut.uio_out.value)
    in_ready = (uout >> 4) & 1
    assert in_ready == 1, f"Post-reset in_ready (uio_out[4]) = {in_ready} (expected 1)"
    dut._log.info(f"Phase 1 OK: uio_oe={uio_oe:08b}, in_ready={in_ready}")


@cocotb.test()
async def test_closed_loop_calibration(dut):
    """Phase 2 & 3: Closed-loop Gain + Offset + Skew calibration strictly via TT pins."""
    cocotb.start_soon(_make_clock(dut.clk, CLOCK_PERIOD_NS).start())

    n_vdl_updates = int(os.environ.get("N_VDL_UPDATES", "140"))
    n_avg_win = min(N_AVG_WIN, n_vdl_updates)

    dut.ena.value = 1
    dut.rst_n.value = 0
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    for _ in range(4):
        await RisingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1
    for _ in range(2):
        await RisingEdge(dut.clk)

    vdl_code_ext = [VDL_MID] * (NUM_ADC - 1)
    mcu_vdl_buf = [VDL_MID] * (NUM_ADC - 1)
    wr_frame_bytes = [0] * NUM_ADC
    s_ideal_ring = [[0.0] * NUM_ADC for _ in range(32)]
    s_raw_ring = [[0.0] * NUM_ADC for _ in range(32)]

    wr_frame_idx = 0
    rd_frame_idx = 0
    wr_ch = 0

    vdl_rd_active = False
    vdl_rd_idx = 0
    samp_rd_active = False
    samp_rd_idx = 0
    samp_rd_buf = [0] * NUM_ADC

    vdl_updates = 0
    cycles = 0

    first_raw_mse = 0.0
    first_cal_mse = 0.0
    first_cnt = 0
    final_cal_mse = 0.0
    final_cnt = 0

    acc_s = [0.0] * NUM_ADC
    acc_y = [0.0] * NUM_ADC
    acc_ss = [0.0] * NUM_ADC
    acc_ys = [0.0] * NUM_ADC
    fit_cnt = 0
    rel_skew_avg = [0.0] * (NUM_ADC - 1)

    raw_first_list = []
    cal_last_list = []
    skew_hist = []

    omega = 2.0 * math.pi * (FREQ / TS_PS)

    rising = RisingEdge(dut.clk)
    falling = FallingEdge(dut.clk)

    while vdl_updates < n_vdl_updates and cycles < MAX_CYCLES:
        await falling
        v = dut.uio_out.value
        if not v.is_resolvable:
            raise AssertionError(f"cycle {cycles}: uio_out={v} uo_out={dut.uo_out.value}")
        uout = int(v)
        #uout = int(dut.uio_out.value)
        assert ((uout >> 5) & 1) == 0 and (uout & 0x0F) == 0, (
            f"Unused uio_out pins non-zero: {uout:08b}"
        )

        in_ready = (uout >> 4) & 1
        sample_ovalid = (uout >> 6) & 1
        vdl_ovalid = (uout >> 7) & 1

        if in_ready:
            if wr_ch == 0:
                slot = wr_frame_idx & 0x1F
                base_sample = wr_frame_idx * NUM_ADC
                for m in range(NUM_ADC):
                    t_nom = (base_sample + m) * TS_PS
                    t_ideal_ps = t_nom + SKEW_PS[0]
                    t_eff_ps = t_nom + SKEW_PS[m] + _vdl_delay_ps(m, vdl_code_ext)
                    s_id = AMP * math.sin(omega * t_ideal_ps)
                    s_raw = GAIN_CH[m] * (AMP * math.sin(omega * t_eff_ps)) + OFFS_CH[m]
                    s_ideal_ring[slot][m] = s_id
                    s_raw_ring[slot][m] = s_raw
                    q_u8 = _quantize_s8_u8(s_raw)
                    wr_frame_bytes[m] = q_u8
                    if vdl_updates < 2:
                        raw_first_list.append(_u8_to_s8(q_u8) / 128.0)
            ui_in_drv = wr_frame_bytes[wr_ch]
            write_drv = 1
            ivalid_drv = 1
        else:
            ui_in_drv = 0
            write_drv = 0
            ivalid_drv = 0

        if not vdl_rd_active and not samp_rd_active:
            if vdl_ovalid:
                vdl_rd_active = True
                vdl_rd_idx = 0
            elif sample_ovalid:
                samp_rd_active = True
                samp_rd_idx = 0

        if vdl_rd_active:
            out_sel_drv = 1
            read_drv = 1
        elif samp_rd_active:
            out_sel_drv = 0
            read_drv = 1
        else:
            out_sel_drv = 0
            read_drv = 0

        dut.ui_in.value = ui_in_drv
        dut.uio_in.value = (out_sel_drv << 3) | (read_drv << 2) | (ivalid_drv << 1) | write_drv

        # Sample combinational uo_out mux BEFORE posedge clk advances addr_sel
        await _timer_ns(1)
        if vdl_rd_active:
            mcu_vdl_buf[vdl_rd_idx] = int(dut.uo_out.value)
        elif samp_rd_active:
            samp_rd_buf[samp_rd_idx] = _u8_to_s8(int(dut.uo_out.value))

        await rising
        cycles += 1

        if write_drv and ivalid_drv:
            if wr_ch == NUM_ADC - 1:
                wr_ch = 0
                wr_frame_idx += 1
            else:
                wr_ch += 1

        if vdl_rd_active:
            if vdl_rd_idx == NUM_ADC - 2:
                for p in range(NUM_ADC - 1):
                    vdl_code_ext[p] = mcu_vdl_buf[p]
                vdl_rd_active = False
                vdl_rd_idx = 0

                rel = [
                    (SKEW_PS[p + 1] + _vdl_delay_ps(p + 1, vdl_code_ext)) - SKEW_PS[0]
                    for p in range(NUM_ADC - 1)
                ]
                skew_hist.append(rel)

                if vdl_updates < 4 or vdl_updates % 20 == 19 or vdl_updates >= n_vdl_updates - n_avg_win:
                    dut._log.info(
                        f"vdl_upd {vdl_updates:3d} (cyc {cycles:7d}): "
                        f"vdl={vdl_code_ext} rel_skew_ps={[round(r, 2) for r in rel]}"
                    )

                if vdl_updates >= n_vdl_updates - n_avg_win:
                    for p in range(NUM_ADC - 1):
                        rel_skew_avg[p] += rel[p] / float(n_avg_win)

                vdl_updates += 1
            else:
                vdl_rd_idx += 1

        if samp_rd_active:
            if samp_rd_idx == NUM_ADC - 1:
                slot = rd_frame_idx & 0x1F
                for m in range(NUM_ADC):
                    y_val = float(samp_rd_buf[m])
                    s_ref = s_ideal_ring[slot][m]
                    if rd_frame_idx < WIN_FRAMES:
                        d_raw = s_raw_ring[slot][m] - s_ref
                        d_cal = y_val - s_ref
                        first_raw_mse += d_raw * d_raw
                        first_cal_mse += d_cal * d_cal
                        first_cnt += 1
                    if vdl_updates >= n_vdl_updates - n_avg_win:
                        d_cal = y_val - s_ref
                        final_cal_mse += d_cal * d_cal
                        final_cnt += 1
                        acc_s[m] += s_ref
                        acc_y[m] += y_val
                        acc_ss[m] += s_ref * s_ref
                        acc_ys[m] += y_val * s_ref
                        cal_last_list.append(y_val / 128.0)

                if vdl_updates >= n_vdl_updates - n_avg_win:
                    fit_cnt += 1
                rd_frame_idx += 1
                samp_rd_active = False
                samp_rd_idx = 0
            else:
                samp_rd_idx += 1

    await FallingEdge(dut.clk)
    dut.uio_in.value = 0
    dut.ui_in.value = 0
    for _ in range(2):
        await RisingEdge(dut.clk)
    await _timer_ns(1)

    assert vdl_updates == n_vdl_updates, (
        f"Timeout: only {vdl_updates}/{n_vdl_updates} VDL updates in {cycles} cycles"
    )
    vdl_ovalid_end = (int(dut.uio_out.value) >> 7) & 1
    assert vdl_ovalid_end == 0, "vdl_ovalid remained high after reading 3 VDL bytes"

    frame_diff = wr_frame_idx - rd_frame_idx
    assert 0 <= frame_diff <= 6, (
        f"Frame balance mismatch: wr={wr_frame_idx}, rd={rd_frame_idx}, diff={frame_diff}"
    )

    tol_ps = 2.5 * VDL_STEP_PS
    for p in range(NUM_ADC - 1):
        assert abs(rel_skew_avg[p]) <= tol_ps, (
            f"ch{p + 1} avg residual skew = {rel_skew_avg[p]:.3f} ps (tol +/-{tol_ps:.2f} ps)"
        )

    raw_rms = math.sqrt(first_raw_mse / float(first_cnt))
    first_cal_rms = math.sqrt(first_cal_mse / float(first_cnt))
    final_cal_rms = math.sqrt(final_cal_mse / float(final_cnt))

    g_vals, b_vals = [], []
    for m in range(NUM_ADC):
        g_fit = (fit_cnt * acc_ys[m] - acc_y[m] * acc_s[m]) / (
            fit_cnt * acc_ss[m] - acc_s[m] * acc_s[m]
        )
        b_fit = (acc_y[m] - g_fit * acc_s[m]) / float(fit_cnt)
        g_vals.append(g_fit)
        b_vals.append(b_fit)
    g_spread = max(g_vals) / min(g_vals) - 1.0
    b_spread = max(b_vals) - min(b_vals)

    dut._log.info(f"Summary | frames wr={wr_frame_idx} rd={rd_frame_idx} | cycles={cycles} | vdl_updates={vdl_updates}")
    dut._log.info(f"Summary | RMS error vs ideal: raw={raw_rms:.3f} LSB -> first_cal={first_cal_rms:.3f} LSB -> final_cal={final_cal_rms:.3f} LSB")
    dut._log.info(f"Summary | Final 8-bit spread: gain={100.0 * g_spread:.3f} %  offset={b_spread:.3f} LSB")
    dut._log.info(f"Summary | Final avg rel skew (last {n_avg_win} win): {[round(x, 3) for x in rel_skew_avg]} ps")

    assert final_cal_rms < 0.6 * raw_rms, f"Insufficient RMS reduction: {raw_rms:.3f} -> {final_cal_rms:.3f} LSB"
    assert g_spread < 0.015, f"Gain spread {100.0 * g_spread:.3f} % >= 1.5 %"
    assert b_spread < 0.6, f"Offset spread {b_spread:.3f} LSB >= 0.6 LSB"

    fs = 1.0 / (TS_PS * 1e-12)
    f_in = FREQ * fs
    raw_arr = np.asarray(raw_first_list, dtype=np.float64)
    cal_arr = np.asarray(cal_last_list, dtype=np.float64)
    (sndr_raw, sfdr_raw, enob_raw), (freqs, p_raw) = compute_sndr_sfdr_enob(raw_arr, fs, f_in)
    (sndr_cal, sfdr_cal, enob_cal), (_, p_cal) = compute_sndr_sfdr_enob(cal_arr, fs, f_in)
    dut._log.info(
        f"Spectral (NumPy) | RAW [SNDR={sndr_raw:.2f} dB, SFDR={sfdr_raw:.2f} dBc, ENOB={enob_raw:.2f}] -> "
        f"CAL [SNDR={sndr_cal:.2f} dB, SFDR={sfdr_cal:.2f} dBc, ENOB={enob_cal:.2f}]"
    )

    plot_path = os.environ.get("PLOT_PATH", "")
    if plot_path:
        min_n = min(len(raw_arr), len(cal_arr))
        _, (freqs_p, p_raw_eq) = compute_sndr_sfdr_enob(raw_arr[:min_n], fs, f_in)
        _, (_, p_cal_eq) = compute_sndr_sfdr_enob(cal_arr[:min_n], fs, f_in)
        if _save_plot(plot_path, freqs_p, p_raw_eq, p_cal_eq, np.asarray(skew_hist)):
            dut._log.info(f"Saved plot to {plot_path}")
        else:
            dut._log.info("Skipped plot: matplotlib not installed")
