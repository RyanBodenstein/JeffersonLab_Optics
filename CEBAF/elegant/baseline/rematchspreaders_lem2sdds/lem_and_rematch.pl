#!/usr/bin/env perl

use Getopt::Long;

use strict;
use warnings;

$| = 1;

my $lem2sdds_file = undef;

#CED login key and workspace
my $login_key = "pro";
my $workspace = "OPS";

my $opt_result = GetOptions("lem2sdds_file:s" => \$lem2sdds_file,
                            "login_key:s" => \$login_key,
                            "workspace:s" => \$workspace
                           );

if (!$opt_result || !defined($lem2sdds_file) || $lem2sdds_file eq "") {
    print "\nUSAGE:\n";
    print "lem_and_rematch.pl -lem2sdds_file=<filename>\n\n";
    print "-lem2sdds_file  SDDS file produced by lem2sdds.  Required.\n\n";
    exit(1);
}

#Clean out any old optimizer log files
system("rm *.log");
system("rm BSY*.parms");

#Create the baseline decks
my $pwd =$ENV{PWD};
system("cd .. ; sh ./makedecksEL ; sh ./makecmdfiles ; cd ${pwd}");

#Apply settings from the lem2sdds file
#Returns rootname of the lattice from INJ to Hall D that
#gets matched with the lem settings
my $ihd_lemmed_matched_root = `./apply_lem.pl -lem2sdds_file=${lem2sdds_file} | tail -n1`;
chomp($ihd_lemmed_matched_root);
print $ihd_lemmed_matched_root."\n";


#Build the ele files to match each segment
if (system("./build_match_cmds.pl -lemmed_rootname=${ihd_lemmed_matched_root} -login_key=${login_key} -workspace=${workspace}")) {
    die("Failed to run ./build_match_cmds.pl -lemmed_rootname=${ihd_lemmed_matched_root}: $!");
}

#Match Injector->NL, each spreader, and each BSY line
if (system("./match_all.pl -lemmed_rootname=${ihd_lemmed_matched_root}")) {
    die("Failed to run ./match_all.pl -lemmed_rootname=${ihd_lemmed_matched_root}: $!");
}
