#!/bin/bash

RESULTS_DIR="$(dirname "$0")/../results/raw"
mkdir -p "$RESULTS_DIR"

WITH_PASS="$RESULTS_DIR/with_pass.csv"
WITHOUT_PASS="$RESULTS_DIR/without_pass.csv"
NO_HINT="$RESULTS_DIR/vectoriser_no_hint.csv"

echo "run_id,time_ms" > "$WITH_PASS"
echo "run_id,time_ms" > "$WITHOUT_PASS"
echo "run_id,time_ms" > "$NO_HINT"

#warm-up run of each binary, not recorded
./runWithPass2D > /dev/null
./runWithoutPass2D > /dev/null
./runVecNoHint > /dev/null

echo "Running 30 timed iterations..."

for i in $(seq 1 30); do
    T=$(./runWithPass2D | grep -E "^[0-9]+" | head -1)
    echo "$i,$T" >> "$WITH_PASS"

    T=$(./runWithoutPass2D | grep -E "^[0-9]+" | head -1)
    echo "$i,$T" >> "$WITHOUT_PASS"

    T=$(./runVecNoHint | grep -E "^[0-9]+" | head -1)
    echo "$i,$T" >> "$NO_HINT"

    echo "Run $i done"
done

echo "Done. Results saved to $RESULTS_DIR"
