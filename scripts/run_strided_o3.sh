#!/bin/bash

RESULTS_DIR="$(dirname "$0")/../results/raw/strided_o3"
mkdir -p "$RESULTS_DIR"

WITH_PASS="$RESULTS_DIR/with_pass.csv"
WITHOUT_PASS="$RESULTS_DIR/without_pass.csv"
NO_HINT="$RESULTS_DIR/vectoriser_no_hint.csv"

echo "run_id,time_ms" > "$WITH_PASS"
echo "run_id,time_ms" > "$WITHOUT_PASS"
echo "run_id,time_ms" > "$NO_HINT"

#warm-up run of each binary, not recorded
./runStridedHintO3 > /dev/null
./runStridedOffO3 > /dev/null
./runStridedNoHintO3 > /dev/null

echo "Running 30 timed iterations..."

for i in $(seq 1 30); do
    T=$(./runStridedHintO3 | grep -oE "^[0-9]+" | head -1)
    echo "$i,$T" >> "$WITH_PASS"

    T=$(./runStridedOffO3 | grep -oE "^[0-9]+" | head -1)
    echo "$i,$T" >> "$WITHOUT_PASS"

    T=$(./runStridedNoHintO3 | grep -oE "^[0-9]+" | head -1)
    echo "$i,$T" >> "$NO_HINT"

    echo "Run $i done"
done

echo "Done. Results saved to $RESULTS_DIR"

