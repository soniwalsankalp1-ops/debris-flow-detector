# Debris flow detector (Verilog, sky130)

A small hardware detector that raises an alarm when ground vibration from a debris
flow rises well above the sensor's normal background noise.

![Chip layout](detector_top.png)

## How it works

1. A 4-sample moving average smooths the 16-bit input (1,000 samples per second).
2. The current shaking level is averaged over about 256 samples.
3. Background noise is learned over the first 4,096 samples, then updated slowly.
4. The alarm turns on when the level exceeds 4 x noise (at least 100 counts).
5. It turns off after 60 s in a row below half of that alarm level.

## Results

Accelerometer #3 from three field experiments:

| Test | Slope | Alarm on | Alarm off* |
|------|-------|----------|------------|
| T-1  | 4 deg  | 18.1 s | 210.4 s |
| T-2  | 7 deg  | 14.0 s | 210.3 s |
| T-3  | 10 deg | 14.8 s | 310.1 s |

One alarm per test, none before the flow. The gate-level netlist matched the RTL.

*To test clearing, 90 s of repeated quiet data (each test's own first 10 s) was
added after each recording. That tail is not recorded data.

## Chip (sky130, LibreLane)

| Measure | Value |
|---------|-------|
| Die size | 220 x 220 um |
| Clock | 25 ns (40 MHz) |
| Setup / hold slack | +4.73 ns / +0.08 ns |
| Estimated power | 2.35 mW |
| DRC, LVS, antenna | Pass |
| Lint warnings | 0 |
| Max slew violations | 0 (all 9 corners) |

## Run it

The dataset is not included. With the Excel file in this folder:

```bash
pip install openpyxl
python make_long.py "Dataset of three Field Experiments.xlsx"
for t in 1 2 3; do
  cp long_T$t.hex long60_T$t.hex
  for i in 1 2 3 4 5 6; do head -n 10000 long_T$t.hex >> long60_T$t.hex; done
done
iverilog -g2012 -o sim detector.v tb_long.v
vvp sim +file=long60_T1.hex
```

Chip layout: `librelane config5.json`

## Limitations

- Three tests from one dataset and one accelerometer.
- Vehicles, footsteps, rain and earthquakes were not tested.
- The 60 s clearing time was chosen after seeing test T-3 clear too early.
- A very quiet slow flow could be missed. A flow already under way at power-up
  would be learned as background noise.
- Not run on an FPGA or fabricated.
- Strong impacts, footsteps, vehicles and rain-like noise can cause false alarms
  in synthetic tests. A confirmation time was tried and rejected: on test T-2 it
  delayed the alarm by about 7 s (100-250 ms) or missed it (500 ms and 1 s).
