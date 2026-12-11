import csv
import statistics

#loads the times (ms) from one csv
def load(path):
    with open(path) as f:
        return [int(row["time_ms"].split()[0]) for row in csv.DictReader(f)]

print("pct   hint   nohint   off   hint speed-up (nohint/hint)")
for pct in [0, 25, 50, 75, 100]:
    h = statistics.median(load(f"results/raw/branchfrac/Hint_{pct}.csv"))
    n = statistics.median(load(f"results/raw/branchfrac/NoHint_{pct}.csv"))
    o = statistics.median(load(f"results/raw/branchfrac/Off_{pct}.csv"))
    print(f"{pct:>3}%  {h:>5}  {n:>6}  {o:>5}   {n/h:.2f}x")


