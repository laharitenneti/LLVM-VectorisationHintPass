#!/bin/bash
#branch-paths test: for 1 to 4 paths in the if, runs hint / nohint / off 30 times each
mkdir -p results/raw/branchpaths

for p in 1 2 3 4; do
    for v in Hint NoHint Off; do
        out=results/raw/branchpaths/${v}_${p}.csv
        echo "run,time_ms" > $out
        #warm-up run, not saved
        ./runPaths$v $p > /dev/null
        for i in $(seq 1 30); do
            t=$(./runPaths$v $p | grep -oE "^[0-9]+")
            echo "$i,$t" >> $out
        done
    done
    echo "done $p paths"
done
