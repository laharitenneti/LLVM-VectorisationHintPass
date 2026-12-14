import csv
import statistics

#loads the times (ms) from one csv
def load(path):
    with open(path) as f:
        return [int(row["time_ms"].split()[0]) for row in csv.DictReader(f)]

print("paths   hint   nohint   off   hint speed-up (nohint/hint)")
for p in [1, 2, 3, 4]:
    h = statistics.median(load(f"results/raw/branchpaths/Hint_{p}.csv"))
    n = statistics.median(load(f"results/raw/branchpaths/NoHint_{p}.csv"))
    o = statistics.median(load(f"results/raw/branchpaths/Off_{p}.csv"))
    print(f"{p:>5}  {h:>5}  {n:>6}  {o:>5}   {n/h:.2f}x")

