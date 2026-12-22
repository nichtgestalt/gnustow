#!/bin/sh

# a testing script specifically for vis.
# it tests the way vis handels output from custom scripts
# this is imortant for converting markdown into a pdf

echo "This message comes from the script"

# this read command is neccesary, becauso otherwise vis would
# just quit after the echo command, which makes it unreadable
read dummy
