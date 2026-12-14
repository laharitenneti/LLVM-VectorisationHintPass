import csv
import statistics

#loads the times (ms) from one csv
def load(path):
    with open(path) as f:
        return [int(row["time_ms"].split()[0]) for row in csv.DictReader(f)]

print("size    compare   hint   nohint   off   hint speed-up (nohint/hint)")
for s in ["big", "small"]:
    for f in [0, 1]:
        h = statistics.median(load(f"results/raw/s441like/Hint_{s}_{f}.csv"))
        n = statistics.median(load(f"results/raw/s441like/NoHint_{s}_{f}.csv"))
        o = statistics.median(load(f"results/raw/s441like/Off_{s}_{f}.csv"))
        cmp = "float" if f else "int"
        print(f"{s:<6}  {cmp:<7}  {h:>5}  {n:>6}  {o:>5}   {n/h:.2f}x")

