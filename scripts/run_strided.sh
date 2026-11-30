#!/bin/bash

RESULTS_DIR="$(dirname "$0")/../results/raw/strided"
mkdir -p "$RESULTS_DIR"

WITH_PASS="$RESULTS_DIR/with_pass.csv"
WITHOUT_PASS="$RESULTS_DIR/without_pass.csv"
NO_HINT="$RESULTS_DIR/vectoriser_no_hint.csv"

echo "run_id,time_ms" > "$WITH_PASS"
echo "run_id,time_ms" > "$WITHOUT_PASS"
echo "run_id,time_ms" > "$NO_HINT"

#warm-up run of each binary, not recorded
./runStridedHint > /dev/null
./runStridedOff > /dev/null
./runStridedNoHint > /dev/null

echo "Running 30 timed iterations..."

for i in $(seq 1 30); do
    T=$(./runStridedHint | grep -oE "^[0-9]+" | head -1)
    echo "$i,$T" >> "$WITH_PASS"

    T=$(./runStridedOff | grep -oE "^[0-9]+" | head -1)
    echo "$i,$T" >> "$WITHOUT_PASS"

    T=$(./runStridedNoHint | grep -oE "^[0-9]+" | head -1)
    echo "$i,$T" >> "$NO_HINT"

    echo "Run $i done"
done

echo "Done. Results saved to $RESULTS_DIR"
