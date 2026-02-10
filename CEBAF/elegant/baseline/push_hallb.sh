#!/bin/bash

workspace=Collimators
s_offset=13.49157

elegant2ced -ele_file=ihb1.ele -start_pass=1 -end_pass=1 -start_element=RRF2E00A \
            -workspace=$workspace -s_offset=$s_offset 

elegant2ced -ele_file=ihb2.ele -start_pass=2 -end_pass=2 -start_element=RRF4E00A \
            -workspace=$workspace -s_offset=$s_offset 

elegant2ced -ele_file=ihb3.ele -start_pass=3 -end_pass=3 -start_element=RRF6E00A \
            -workspace=$workspace -s_offset=$s_offset 

elegant2ced -ele_file=ihb4.ele -start_pass=4 -end_pass=4 -start_element=RRF8E00A \
            -workspace=$workspace -s_offset=$s_offset 

elegant2ced -ele_file=ihb5.ele -start_pass=5 -end_pass=5 -start_element=RRFAE00A \
            -workspace=$workspace -s_offset=$s_offset 

