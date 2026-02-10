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
my $ihd_lemmed_matched_root = undef;
my $verbose = undef;

my $opt_result = GetOptions("workspace:s" => \$workspace,
                            "lemmed_rootname:s" => \$ihd_lemmed_matched_root,
                            "test" => \$test,
                            "verbose" => \$verbose
                           );

if (!$opt_result
    || !defined($workspace) || $workspace eq ""
    || !defined($ihd_lemmed_matched_root) || $ihd_lemmed_matched_root eq ""
    
   ) {
    print "\nUSAGE:\n";
    print "push_to_ced.pl -lemmed_rootname=<filename> -workspace=<workspace> -test\n\n";
    print "-lemmed_rootname \n\n";
    print "-workspace  CED workspace to update.  Required.\n";
    print "-verbose  Produce verbose output.  Optional.\n\n";
    print "-test Test mode.  Don't actually write to CED.  Optional.\n\n";
    exit(1);
}

#S-coordinate at the start of the INJ deck
#(just downstream of the Booster)
my $s_offset = 13.49086800;

my $n_particles_per_bunch = 1024;

#Push injector spectrometer lines
#(Push these first so that the startight-ahead dipole
#settings remain in place after all the importing is done)
foreach (qw(INJ_TO_3D_MOTT INJ_TO_5D_SPECTROMETER)) {
    #Copy the ele file from baseline and change the lattice
    #to the newly rematched lattice
    copy("../${_}.ele", "${_}.ele");
    my @ele_file_arr = ();
    tie(@ele_file_arr, 'Tie::File', $_.".ele");
    (tied @ele_file_arr)->defer;
    for (my $line = 0; $line < scalar(@ele_file_arr); $line++) {
        if ($ele_file_arr[$line] =~ m/lattice=/) {
            $ele_file_arr[$line] = "lattice=\"${ihd_lemmed_matched_root}_matched.lte\",";
            last;
        }
    }
    (tied @ele_file_arr)->flush;

    #Run elegant2ced to import into CED
    my $cmd = "elegant2ced ";
    $cmd .= "-ele_file=${_}.ele ";
    $cmd .= "-start_pass=1 -end_pass=1 ";
    $cmd .= "-s_offset=${s_offset} ";
    $cmd .= "-workspace=${workspace} ";
   
    if ($test) {
        $cmd .= "-test ";
    }

    if ($verbose) {
        $cmd .= "-verbose ";
    }

    print $cmd."\n";

    if (system($cmd)) {
        die($cmd);
    }
}



#Push the matched Inj->HallD deck
my $cmd = "elegant2ced ";
$cmd .= "-ele_file=${ihd_lemmed_matched_root}.ele ";
$cmd .= "-start_pass=1 -end_pass=5.5 ";
$cmd .= "-s_offset=${s_offset} ";
$cmd .= "-workspace=${workspace} ";

if ($test) {
    $cmd .= "-test";
}

if ($verbose) {
    $cmd .= "-verbose ";
}

print $cmd."\n";

if (system($cmd)) {
    die;
}


#Push the matched BSY and Hall lines
#ORDER IS IMPORTANT HERE
#We must do the "STRAIGHT" lines before the normal
#through-the-Compton lines so that the Compton dipoles
#end up set correctly in CED.
#foreach my $hall (qw(A_STRAIGHT A B C)) {
foreach my $hall (qw(C)) {
    for (my $pass = 1; $pass <= 5; $pass++) {
        my $lattice = "../ih".lc($hall).$pass."nodup.lte";
        my $ele_file = "./ih".lc($hall).$pass."lemmed_matched.ele";        
        my $beamline = "IH".$hall.$pass;
        
        if ($hall =~ m/STRAIGHT/) {
            $lattice =~ s/_straight//;
            $ele_file =~ s/_straight//;
        }
        
        my $bsy_parms = "";
        my $start_element = "";
        switch ($pass) {
            case 1 {
                $bsy_parms = "BSY2MATCH.parms";
                $start_element = "ITV2E02";
            };
              
            case 2 {
                $bsy_parms = "BSY4MATCH.parms";
                $start_element = "ITV4E02";
            };
            
            case 3 {
                $bsy_parms = "BSY6MATCH.parms";
                $start_element = "ITV6E02";
            };
            
            case 4 {
                $bsy_parms = "BSY8MATCH.parms";
                $start_element = "ITV8E02";
            };
              
            case 5 {
                $bsy_parms = "BSYAMATCH.parms";
                $start_element = "ITVAE02";
            };
        };
        
        copy("../INJ.ele", $ele_file);
        my @ele_file_arr = ();
        tie(@ele_file_arr, 'Tie::File', $ele_file);
        (tied @ele_file_arr)->defer;

        for (my $line = 0; $line < scalar(@ele_file_arr); $line++) {
            if ($ele_file_arr[$line] =~ m/lattice=/) {
                $ele_file_arr[$line] = "lattice=\"${lattice}\",";
                $ele_file_arr[$line] .= "\nsigma=%s.sig,";
                $ele_file_arr[$line] .= "\nalways_change_p0=1,";
            }

            if ($ele_file_arr[$line] =~ m/use_beamline=/) {
                $ele_file_arr[$line] = "use_beamline=\"${beamline}\",";
            }

            if ($ele_file_arr[$line] =~ m/n_particles_per_bunch=/) {
                $ele_file_arr[$line] = "n_particles_per_bunch=${n_particles_per_bunch},";
            }

            if ($ele_file_arr[$line] =~ m/\&twiss_output/) {
                $ele_file_arr[$line] = "\n";
                
                #If we're doing straight-ahead rather than through
                #the Compton chicane, set the Compton dipoles off
                if ($hall eq "A_STRAIGHT") {
                    $ele_file_arr[$line] .= "\n&alter_elements ";
                    $ele_file_arr[$line] .= "name=MCP1P0*, ";
                    $ele_file_arr[$line] .= "item=ANGLE, value=0 ";
                    $ele_file_arr[$line] .= "&end ";
                    
                    $ele_file_arr[$line] .= "\n&alter_elements ";
                    $ele_file_arr[$line] .= "name=MCP1P0*, ";
                    $ele_file_arr[$line] .= "item=E1, value=0 ";
                    $ele_file_arr[$line] .= "&end ";
                      
                    $ele_file_arr[$line] .= "\n&alter_elements ";
                    $ele_file_arr[$line] .= "name=MCP1P0*, ";
                    $ele_file_arr[$line] .= "item=E2, value=0 ";
                    $ele_file_arr[$line] .= "&end ";

                }

                #Force the elevation change for Halls A and C
                if ($hall eq "A" || $hall eq "A_STRAIGHT") {
                    $ele_file_arr[$line] .= "\n&insert_elements ";
                    $ele_file_arr[$line] .= "name=ITV2C00, ";
                    $ele_file_arr[$line] .= "insert_before=1, ";
                    $ele_file_arr[$line] .= "element_def=\"LAM_ELEV: FLOOR, ";
                    $ele_file_arr[$line] .= "X=-80.6, Y=100.022, Z=-256.32181, ";
                    $ele_file_arr[$line] .= "THETA=3.14159265358979\" ";
                    $ele_file_arr[$line] .= "&end ";
                }

                if ($hall eq "C" || $hall eq "A_STRAIGHT") {
                    $ele_file_arr[$line] .= "\n&insert_elements ";
                    $ele_file_arr[$line] .= "name=ITV2C00, ";
                    $ele_file_arr[$line] .= "insert_before=1, ";
                    $ele_file_arr[$line] .= "element_def=\"LAM_ELEV: FLOOR, ";
                    $ele_file_arr[$line] .= "X=-80.6, Y=99.978, Z=-256.32181, ";
                    $ele_file_arr[$line] .= "THETA=3.14159265358979\" ";
                    $ele_file_arr[$line] .= "&end ";
                }

                $ele_file_arr[$line] .= "\n&load_parameters ";
                $ele_file_arr[$line] .= "filename=\"${ihd_lemmed_matched_root}.parms\", ";
                $ele_file_arr[$line] .= "change_defined_values=1, ";
                $ele_file_arr[$line] .= "allow_missing_elements=1, ";
                $ele_file_arr[$line] .= "allow_missing_parameters=1 ";
                $ele_file_arr[$line] .= "&end ";

                $ele_file_arr[$line] .= "\n&load_parameters ";
                $ele_file_arr[$line] .= "filename=\"${bsy_parms}\", ";
                $ele_file_arr[$line] .= "change_defined_values=1, ";
                $ele_file_arr[$line] .= "allow_missing_elements=1, ";
                $ele_file_arr[$line] .= "allow_missing_parameters=1 ";
                $ele_file_arr[$line] .= "&end ";

                                
                #Make sure SR effects are turned on
                $ele_file_arr[$line] .= "\n&alter_elements name=* item=ISR value=1 type=CSBEND &end \n";
                $ele_file_arr[$line] .= "\n&alter_elements name=* item=ISR value=1 type=KQUAD &end \n";
                $ele_file_arr[$line] .= "\n&alter_elements name=* item=SYNCH_RAD value=1 type=CSBEND &end \n";
                $ele_file_arr[$line] .= "\n&alter_elements name=* item=SYNCH_RAD value=1 type=KQUAD &end \n";
                $ele_file_arr[$line] .= "\n&alter_elements name=* item=USE_RAD_DIST value=1 type=CSBEND &end \n";
                $ele_file_arr[$line] .= "\n&alter_elements name=R1* item=LOCK_PHASE value=1 &end \n";
                $ele_file_arr[$line] .= "\n&alter_elements name=R2* item=LOCK_PHASE value=1 &end \n";
                $ele_file_arr[$line] .= "\n";

                $ele_file_arr[$line] .= "\n&twiss_output";
                
            }
        }
        
        (tied @ele_file_arr)->flush;

        my $cmd = "elegant2ced -workspace=${workspace} -s_offset=${s_offset} ";
        $cmd .= "-ele_file=${ele_file} ";
        $cmd .= "-start_element=${start_element} ";
        $cmd .= "-start_pass=${pass} -end_pass=${pass} ";
        if ($test) {
            $cmd .= "-test ";
        }

        if ($verbose) {
            $cmd .= "-verbose ";
        }

        print $cmd."\n";

        if (system($cmd)) {
             die($cmd);
        }

        unlink($ele_file);
    }
}
