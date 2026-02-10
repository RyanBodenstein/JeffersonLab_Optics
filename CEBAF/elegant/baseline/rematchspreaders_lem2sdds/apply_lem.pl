#!/usr/bin/env perl

use File::Copy;
use Tie::File;
use Getopt::Long;

use strict;
use warnings;

$| = 1;

##Take a lem2sdds files and apply the gradients and quad settings
#to baseline/ihdnodup.lte.  Returns rootname of the elegant deck with the lem2sdds
#settings applied.

my $lem2sdds_file = undef;

my $opt_result = GetOptions("lem2sdds_file:s" => \$lem2sdds_file);
if (!$opt_result || !defined($lem2sdds_file) || $lem2sdds_file eq "") {
    print "\nUSAGE:\n";
    print "apply_lem.pl -lem2sdds_file=<filename>\n\n";
    print "-lem2sdds_file  SDDS file produced by lem2sdds.  Required.\n\n";
    print "Take a lem2sdds files and apply the gradients and quad settings\n";
    print "to baseline/ihdnodup.lte.  Returns the rootname of the elegant deck\n";
    print "with the lem2sdds settings applied.\n\n";
    exit(1);
}

my $rootname = "ihdnodup_${lem2sdds_file}";
$rootname =~ s/\.sdds//;

my $lattice = $rootname.".lte";
my $ele_file = $rootname.".ele";

#Add or subtract VOLTs from the lock cavities so the linac energies
#match the intended values
my $lem2sdds_file_efixed = `./fix_energies.pl -lem2sdds_file=${lem2sdds_file}`;
chomp($lem2sdds_file_efixed);

#Use baseline/INJ.ele as the input template to apply lem2sdds
#settings to the ihd deck
my $apply_lem_ele = "./apply_lem2sdds.ele";
copy("../INJ.ele", $apply_lem_ele);

my @ele_tmp = ();
tie(@ele_tmp, 'Tie::File', $apply_lem_ele);

my $i;
for ($i = 0; $i < scalar(@ele_tmp); ++$i) {
    #Load INJ->HALLD lattice
    if ($ele_tmp[$i] =~ m/lattice=/) {
        $ele_tmp[$i] = "lattice=\"../ihdnodup.lte\",";
    }

    if ($ele_tmp[$i] =~ m/use_beamline=/) {
        $ele_tmp[$i] = "use_beamline=\"IHD\",";
    }

    if ($ele_tmp[$i] =~ m/\&twiss_output/) {
        my $cmds = "\n";
        #Make sure SR effects are turned on
        $cmds .= "&alter_elements name=* item=ISR value=1 type=CSBEND &end\n";
        $cmds .= "&alter_elements name=* item=ISR value=1 type=KQUAD &end\n";
        $cmds .= "&alter_elements name=* item=SYNCH_RAD value=1 type=CSBEND &end\n";
        $cmds .= "&alter_elements name=* item=SYNCH_RAD value=1 type=KQUAD &end\n";
        $cmds .= "&alter_elements name=* item=USE_RAD_DIST value=1 type=CSBEND &end\n";
        $cmds .= "&alter_elements name=R1* item=LOCK_PHASE value=1 &end\n";
        $cmds .= "&alter_elements name=R2* item=LOCK_PHASE value=1 &end\n";
        $cmds .= "\n";

        #Load the lem2sdds file, set change_defined_values=1
        #so the lem2sdds settings get saved with &save_lattice.
        $cmds .= "&load_parameters\n";
        $cmds .= "filename=${lem2sdds_file_efixed},\n";
        $cmds .= "change_defined_values=1,\n";
        $cmds .= "allow_missing_elements=1\n";
        $cmds .= "&end\n";
        $cmds .= "\n";
        $ele_tmp[$i] = $cmds.$ele_tmp[$i];
    }
}

my $lattice_matched = $rootname."_matched.lte";

my $save_cmd = "&save_lattice ";
$save_cmd .= "filename=\"".$lattice_matched."\" ";
$save_cmd .= "&end\n";
push(@ele_tmp, $save_cmd);

untie(@ele_tmp);

#Run elegant to apply lem2sdds settings to the ihd deck
if (system("elegant ${apply_lem_ele} >> /dev/null")) {
    die("elegant ${apply_lem_ele} failed");
}

#Use baseline/INJ to create ihd_lemmed_matched.ele to
#track matched results from INJ to Hall D
copy("../INJ.ele", $ele_file);



@ele_tmp = ();
tie(@ele_tmp, 'Tie::File', $ele_file);

for ($i = 0; $i < scalar(@ele_tmp); ++$i) {
    if ($ele_tmp[$i] =~ m/lattice=/) {
        $ele_tmp[$i] = "lattice=\"${lattice_matched}\",";
    }

    if ($ele_tmp[$i] =~ m/use_beamline=/) {
        $ele_tmp[$i] = "use_beamline=\"IHD\",";
    }

    if ($ele_tmp[$i] =~ m/centroid=/) {
        $ele_tmp[$i] .= "\n\n";
        $ele_tmp[$i] .= "sigma=%s.sig,\n\n";
        $ele_tmp[$i] .= "always_change_p0=1,\n\n";
    }

    if ($ele_tmp[$i] =~ m/n_particles_per_bunch=/) {
        $ele_tmp[$i] = "n_particles_per_bunch=1024,\n";
    }
}

untie(@ele_tmp);

print "NEXT STEP:  To build all the command files for matching:\n\n";
print "./build_match_cmds.pl -lemmed_rootname=${rootname}\n\n";


print $rootname."\n";
