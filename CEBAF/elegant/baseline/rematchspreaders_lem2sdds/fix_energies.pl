#!/usr/bin/env perl
BEGIN {
}

use File::Copy;
use Tie::File;
use Getopt::Long;
use File::Temp qw(mktemp);
use Data::Dumper;

use strict;
use warnings;

$| = 1;

##Add or subtract VOLTs from the lock cavities in a
#lem2sdds file so that the linac gains match the MMS
#values in the lem2sdds file.
#Returns a copy of the lem2sdds file with .efixed
#appended to the filename and correct linac gains.

my $lem2sdds_file_orig = undef;

my $opt_result = GetOptions("lem2sdds_file:s" => \$lem2sdds_file_orig);
if (!$opt_result || !defined($lem2sdds_file_orig) || $lem2sdds_file_orig eq "") {
    print "\nUSAGE:\n";
    print "fix_energies.pl -lem2sdds_file=<filename>\n\n";
    print "-lem2sdds_file  SDDS file produced by lem2sdds.  Required.\n\n";
    print "Add or subtract VOLTs from the lock cavities in a lem2sdds\n";
    print "file so that the linac gains match the MMS values in the\n";
    print "lem2sdds file. Returns a copy of the lem2sdds file with .efixed\n";
    print "appended to the filename and correct linac gains.\n\n";
    exit(1);
}

#Keep the original lem2sdds file
my $lem2sdds_file = $lem2sdds_file_orig.".efixed";
copy($lem2sdds_file_orig, $lem2sdds_file);

my @temp_files = ();

#Get the intended Injector energy gain from the lem2sdds file
my $inj_e = `sdds2stream ${lem2sdds_file} -par=MMSINJEGAIN`;
chomp($inj_e);
$inj_e *= 1e6;

#Compute the difference between intended vs actual energy in the deck
my $inj_sum = `sddsprocess ${lem2sdds_file} -pipe=out -match=column,ElementName='R0[34]*' -process=ParameterValue,sum,inj_sum | sdds2stream -pipe=in -par=inj_sum`;
chomp($inj_sum);
$inj_sum += 6.74e6;

my $inj_diff = $inj_e - $inj_sum;

#Divide the difference over the available lock cavities
my $divisor = 0.0;
foreach my $cav (qw(R047 R048)) {
    my $v = `sdds2stream ${lem2sdds_file} -col=ElementName,ElementParameter,ParameterValue | grep ${cav} | grep ' VOLT ' | awk '{print \$3}' | head -n1`;
    chomp($v);
    #If VOLT=0, consider the lock cavity unavailable
    if ($v > 0.0) {
        $divisor++;
    }
}

#Adjust the lock cavity VOLTs to meet the intended energy gain
foreach my $cav (qw(R047 R048)) {    
    my $temp_file = mktemp("/tmp/${cav}.sdds.XXXXXX");
    my $cmd = "sddsprocess ${lem2sdds_file} ${temp_file} ";
    $cmd .= "-match=column,ElementName=${cav} ";
    $cmd .= "-match=column,ElementParameter=VOLT ";
    $cmd .= "-redefine=column,ParameterValue,\"${inj_diff} ${divisor} / ParameterValue +\"";
    system($cmd);
    push(@temp_files, $temp_file);
}


#Same for the North Linac
my $nl_e = `sdds2stream ${lem2sdds_file} -par=MMSLIN1EGAIN`;
chomp($nl_e);
$nl_e *= 1e6;

my $nl_sum = `sddsprocess ${lem2sdds_file} -pipe=out -match=column,ElementName='R1*' -process=ParameterValue,sum,nl_sum | sdds2stream -pipe=in -par=nl_sum`;
chomp($nl_sum);

my $nl_diff = $nl_e - $nl_sum;

$divisor = 0.0;
foreach my $cav (qw(R1J1 R1J2 R1J3 R1J4 R1J5 R1J6 R1J7 R1J8)) {
    my $v = `sdds2stream ${lem2sdds_file} -col=ElementName,ElementParameter,ParameterValue | grep ${cav} | grep ' VOLT ' | awk '{print \$3}' | head -n1`;
    chomp($v);
    if ($v > 0.0) {
        $divisor++;
    }
}

foreach my $cav (qw(R1J1 R1J2 R1J3 R1J4 R1J5 R1J6 R1J7 R1J8)) {
    my $temp_file = mktemp("/tmp/${cav}.sdds.XXXXXX");
    my $cmd = "sddsprocess ${lem2sdds_file} ${temp_file} ";
    $cmd .= "-match=column,ElementName=${cav} ";
    $cmd .= "-match=column,ElementParameter=VOLT ";
    $cmd .= "-redefine=column,ParameterValue,\"${nl_diff} ${divisor} / ParameterValue +\"";
    system($cmd);
    push(@temp_files, $temp_file);
}


#Again for the South Linac
my $sl_e = `sdds2stream ${lem2sdds_file} -par=MMSLIN2EGAIN`;
chomp($sl_e);
$sl_e *= 1e6;

my $sl_sum = `sddsprocess ${lem2sdds_file} -pipe=out -match=column,ElementName='R2*' -process=ParameterValue,sum,sl_sum | sdds2stream -pipe=in -par=sl_sum`;
chomp($sl_sum);

my $sl_diff = $sl_e - $sl_sum;

$divisor = 0.0;
foreach my $cav (qw(R2J1 R2J2 R2J3 R2J4 R2J5 R2J6 R2J7 R2J8)) {
    my $v = `sdds2stream ${lem2sdds_file} -col=ElementName,ElementParameter,ParameterValue | grep ${cav} | grep ' VOLT ' | awk '{print \$3}' | head -n1`;
    chomp($v);
    if ($v > 0.0) {
        $divisor++;
    }
}

foreach my $cav (qw(R2J1 R2J2 R2J3 R2J4 R2J5 R2J6 R2J7 R2J8)) {
    my $temp_file = mktemp("/tmp/${cav}.sdds.XXXXXX");
    my $cmd = "sddsprocess ${lem2sdds_file} ${temp_file} ";
    $cmd .= "-match=column,ElementName=${cav} ";
    $cmd .= "-match=column,ElementParameter=VOLT ";
    $cmd .= "-redefine=column,ParameterValue,\"${sl_diff} ${divisor} / ParameterValue +\"";
    system($cmd);
    push(@temp_files, $temp_file);
}


#Combine all the files with the adjusted VOLTs into the lem2sdds file
my $cmd = "sddscombine ${lem2sdds_file} ";
foreach (@temp_files) {
    $cmd .= $_." ";
}

$cmd .= "${lem2sdds_file}.new -merge -overWrite ";
system($cmd);
rename("${lem2sdds_file}.new", $lem2sdds_file);
system("sddsconvert -ascii -noWarnings ${lem2sdds_file}");


print $lem2sdds_file."\n";

