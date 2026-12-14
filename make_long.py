"""Write the FULL accelerometer #3 recording of each test to long_T1/T2/T3.hex.

After the real recording, the test's own quiet first 10 s is added 3 times
(30 s), to check that the alarm clears when the ground is quiet again.

Usage:  py make_long.py "Dataset of three Field Experiments.xlsx"
"""
import sys

from openpyxl import load_workbook

COLUMNS = {"T1": 4, "T2": 11, "T3": 18}   # Acc #3 of each test (column A is 0)
GAIN = 500

book = load_workbook(sys.argv[1], read_only=True, data_only=True)
data = {name: [] for name in COLUMNS}
ended = set()
print("reading the whole sheet, this takes a few minutes...")
for row in book.worksheets[0].iter_rows(min_row=2, values_only=True):
    for name, column in COLUMNS.items():
        value = row[column] if column < len(row) else None
        if not isinstance(value, (int, float)):
            ended.add(name)               # stop at the first missing value
        elif name not in ended:
            data[name].append(value)

for name, samples in data.items():
    baseline = sum(samples[:5000]) / 5000
    words = [max(-32768, min(32767, round((x - baseline) * GAIN))) for x in samples]
    words_out = words + words[:10000] * 3
    with open(f"long_{name}.hex", "w") as f:
        f.writelines(f"{v & 0xFFFF:04X}\n" for v in words_out)
    print(f"{name}: real recording ends at {len(words)} ms, "
          f"file ends at {len(words_out)} ms")
