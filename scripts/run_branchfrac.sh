#!/bin/bash
#branch-fraction test: for each % of elements going into the if, runs hint / nohint / off 30 times each
mkdir -p results/raw/branchfrac

for pct in 0 25 50 75 100; do
    for v in Hint NoHint Off; do
        out=results/raw/branchfrac/${v}_${pct}.csv
        echo "run,time_ms" > $out
        #warm-up run, not saved
        ./runFrac$v $pct > /dev/null
        for i in $(seq 1 30); do
            t=$(./runFrac$v $pct | grep -oE "^[0-9]+")
            echo "$i,$t" >> $out
        done
    done
    echo "done $pct%"
done

