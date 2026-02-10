#!/bin/bash

for c in 1 2 3 4 5 6 7
do
    echo "0L04-$c"
    ced -wrkspc setup_345 -set -e 0L04-$c -p Bypassed -v 1
done

for z in 12 13 14 15 16 17 18 20 21 22 23 24 25 26
do
    for c in 1 2 3 4 5 6 7 8
    do
        echo "1L$z-$c"
        ced -wrkspc setup_345 -set -e 1L$z-$c -p Bypassed -v 1
    done
done

for z in 14 15 16 17 18 20 21 22 23 24 25 26
do
    for c in 1 2 3 4 5 6 7 8
    do
        echo "2L$z-$c"
        ced -wrkspc setup_345 -set -e 2L$z-$c -p Bypassed -v 1
    done
done
