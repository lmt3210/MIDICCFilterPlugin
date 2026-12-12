#!/bin/bash

echo "Insert MIDICCFilter into a host"
read key

for j in {1,16}
do
    echo "Click the Select All button"
    read key

    ( set -x ; sendmidi dev "IAC 1" ch $j on 60 127 )
    ( set -x ; sendmidi dev "IAC 1" ch $j off 60 127 )
    ( set -x ; sendmidi dev "IAC 1" ch $j on 61 127 )
    ( set -x ; sendmidi dev "IAC 1" ch $j off 61 127 )
    ( set -x ; sendmidi dev "IAC 1" ch $j on 62 127 )
    ( set -x ; sendmidi dev "IAC 1" ch $j off 62 127 )
    ( set -x ; sendmidi dev "IAC 1" ch $j pp 62 127 )
    ( set -x ; sendmidi dev "IAC 1" ch $j pc 09 )
    ( set -x ; sendmidi dev "IAC 1" ch $j pc 29 )
    ( set -x ; sendmidi dev "IAC 1" ch $j pc 55 )
    ( set -x ; sendmidi dev "IAC 1" ch $j cp 52 00 )
    ( set -x ; sendmidi dev "IAC 1" ch $j pb 55 00 )
    ( set -x ; sendmidi dev "IAC 1" ch start )
    ( set -x ; sendmidi dev "IAC 1" ch stop )
    ( set -x ; sendmidi dev "IAC 1" ch cont )
    ( set -x ; sendmidi dev "IAC 1" syx hex 7e 7f 09 01 )
    ( set -x ; sendmidi dev "IAC 1" syx hex 7e 7f 00 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 )
    ( set -x ; sendmidi dev "IAC 1" ch mc )
    ( set -x ; sendmidi dev "IAC 1" ch as )
    ( set -x ; sendmidi dev "IAC 1" ch tun )
    ( set -x ; sendmidi dev "IAC 1" ch spp 12345 )
    ( set -x ; sendmidi dev "IAC 1" ch ss 44 )

    echo "Verify that only non-CC data for channel $j is output"
    read key

    for i in {0..127}
    do
        num=$((127 - $i))
        ( set -x ; sendmidi dev "IAC 1" ch $j cc $i $num )
    done

    echo "Verify that all CCs are output for channel $j"
    read key
    echo "Click the Deselect All button"
    read key

    for i in {0..127}
    do
        num=$((127 - $i))
        ( set -x ; sendmidi dev "IAC 1" ch $j cc $i $num )
    done

    echo "Verify that no CCs are output for channel $j"
    read key
    echo "Select CCs 0, 1, 3, 7, 56, 74, and 127"
    read key

    for i in {0..127}
    do
        num=$((127 - $i))
        ( set -x ; sendmidi dev "IAC 1" ch $j cc $i $num )
    done

    echo "Verify only CCs 0, 1, 3, 7, 56, 74, and 127 are output for channel $j"
    read key
done

echo "Test complete!"

