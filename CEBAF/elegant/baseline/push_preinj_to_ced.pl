#!/usr/bin/env perl

use Switch;
use File::Copy;
use Tie::File;
use Getopt::Long;

use strict;
use warnings;

$| = 1;

my $workspace = undef;
my $test = undef;

my $opt_result = GetOptions("workspace:s" => \$workspace,
                            "test" => \$test
                           );

if (!$opt_result || !defined($workspace) || $workspace eq "") {
    print "\nUSAGE:\n";
    print "push_to_ced.pl -workspace=<filename> -test\n\n";
    print "-workspace  CED workspace to update.  Required.\n";
    print "-test Test mode.  Don't actually write to CED.  Optional.\n\n";
    exit(1);
}


#S-coordinate at the start of the PREINJ deck
# s=0 is 19cm downstream of the cathode
my $s_offset = 0;

my @decks = qw(GUN_TO_1D_SPECTROMETER PREINJ);
foreach (@decks) {
    #The GUN_TO_1D deck must be pushed first so that pushing the PREINJ deck
    #sets the MBO0I06 CED properties properly
    my $cmd = "elegant2ced ";
    $cmd .= "-ele_file=${_}.ele ";
    $cmd .= "-start_pass=1 -end_pass=1 ";
    $cmd .= "-s_offset=${s_offset} ";
    $cmd .= "-workspace=${workspace} ";

    if ($test) {
        $cmd .= "-test";
    }

    print $cmd."\n";

    if (system($cmd)) {
        die;
    }
}
