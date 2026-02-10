#!/usr/bin/env perl
use Getopt::Long;

use strict;
use warnings;

$| = 1;


#rootname of the elegant deck with lem2sdds applied
#This will be INJ->HD, like ihdnodup, with lem applied.
my $lemmed_rootname = undef;

my $opt_result = GetOptions("lemmed_rootname:s" => \$lemmed_rootname);
if (!$opt_result || !defined($lemmed_rootname) || $lemmed_rootname eq "") {
    print "\nUSAGE:\n";
    print "match_all.pl -lemmed_rootname=<filename>\n\n";
    print "-lemmed_rootname  SDDS file produced by lem2sdds.  Required.\n\n";
    exit(1);
}

#rematch INJ->NL and each spreader
my @segments = qw(INJ ARC1 ARC2 ARC3 ARC4 ARC5 ARC6 ARC7 ARC8 ARC9 ARCA
                  BSY2 BSY4 BSY6 BSY8 BSYA HALLD);

foreach (@segments) {
    if (system("elegant ${_}MATCH.ele")) {
        die("elegant ${_}MATCH.ele failed");
    }

    #Die if the match failed to converge
    my @results = `grep 'Optimization results:' -A 1 ${_}MATCH.log | awk '{print \$5}'`;
    chomp(@results);
    if ($results[1] != 0) {
        die("${_} MATCH FAILED TO CONVERGE: value = ".$results[1]);
    }
    
    #Rerun elegant on the matched deck to get the input Twiss
    #for the next segment
    if ($_ !~ m/BSY/) {
        if (system("elegant ${lemmed_rootname}.ele")) {
            die("elegant ${lemmed_rootname}.ele failed");
        }
    }
}

#Parse out the optimizer log files and print out the values
#of the optimization functions for each segment match
foreach (@segments) {
    print $_." ";
    my @results = `grep 'Optimization results:' -A 1 ${_}MATCH.log`;
    chomp(@results);
    print $results[1]."\n";
}

print "\n".$lemmed_rootname."\n";

#Plot the results for Inj to Hall D
system("perl ../sdplot.pl ${lemmed_rootname}.twi");

print "NEXT STEP: To push the matched deck to CED:\n\n";
print "./push_to_ced.pl -workspace=<workspace> -lemmed_rootname=${lemmed_rootname}\n\n";
