import statistics
import csv
import sys

#folder with the three CSVs; defaults to the matrix add results
folder = sys.argv[1] if len(sys.argv) > 1 else "results/raw"

def load(path):
	times = []
	with open(path) as f:
		reader = csv.DictReader(f)
		for row in reader:
			times.append(int(row["time_ms"].split()[0]))  #keeping only the number, dropping " ms"
	return times

def report(name, times):
	print(f"=== {name} ===")
	print(f"  Median:  {statistics.median(times)} ms")
	print(f"  Min:     {min(times)} ms")
	print(f"  Max:     {max(times)} ms")
	print(f"  Stdev:   {statistics.stdev(times):.2f} ms\n")

without_pass = load(f"{folder}/without_pass.csv")
no_hint = load(f"{folder}/vectoriser_no_hint.csv")
with_pass = load(f"{folder}/with_pass.csv")

report("Vectoriser off (old 'without pass')", without_pass)
report("Vectoriser on, no hint", no_hint)
report("Vectoriser on, with hint (my pass)", with_pass)

off_median = statistics.median(without_pass)
nohint_median = statistics.median(no_hint)
hint_median = statistics.median(with_pass)

#what the vectoriser itself does
print("=== Vectoriser effect (off vs on, no hint) ===")
print(f"  {off_median / nohint_median:.2f}x faster")

#what my hint adds on top of the vectoriser
print("\n=== Hint effect (no hint vs with hint) ===")
print(f"  {nohint_median / hint_median:.2f}x")
print(f"  difference: {nohint_median - hint_median} ms")
