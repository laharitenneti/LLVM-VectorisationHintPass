#!/bin/bash
#s441-like test: 2 sizes x (int or float compare) x hint / nohint / off, 30 runs each
mkdir -p results/raw/s441like

for s in big small; do
    for f in 0 1; do
        for v in Hint NoHint Off; do
            out=results/raw/s441like/${v}_${s}_${f}.csv
            echo "run,time_ms" > $out
            #warm-up run, not saved
            ./runS441${v}_$s $f > /dev/null
            for i in $(seq 1 30); do
                t=$(./runS441${v}_$s $f | grep -oE "^[0-9]+")
                echo "$i,$t" >> $out
            done
        done
        echo "done $s float=$f"
    done
done

