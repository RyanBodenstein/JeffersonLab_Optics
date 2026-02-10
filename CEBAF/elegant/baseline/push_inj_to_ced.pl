#!/usr/bin/env perl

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


#S-coordinate at the start of the INJ deck
#is just downstream of the booster
my $s_offset = 13.49086800;

my @decks = qw(INJ_TO_3D_MOTT INJ_TO_5D_SPECTROMETER INJ);
foreach (@decks) {
    #The spectrometer decks must be pushed first so that pushing
    #the INJ deck sets the MDL0L02 CED properties properly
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
