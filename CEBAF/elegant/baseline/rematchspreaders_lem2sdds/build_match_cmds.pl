#!/usr/bin/env perl

#Build the .ele files for matching
#INJ, each spreader, and each BSY line

BEGIN {
    unshift(@INC, "/cs/certified/apps/swig/cedlib/6.5/perl/native/lib/${ENV{HOST_ARCH}}");
    unshift(@INC, "/cs/prohome/apps/q/qsUtility/pro/lib");
}

use File::Copy;
use Tie::File;
use Getopt::Long;
use Switch;

use cedlib;
use DataCollector;

use strict;
use warnings;

$| = 1;

#rootname of the elegant deck with lem2sdds applied
#This will be INJ->HD, like ihdnodup, with lem applied.
my $lemmed_rootname = undef;

#CED login key and workspace
my $login_key = "pro";
my $workspace = "OPS";

my $opt_result = GetOptions("lemmed_rootname:s" => \$lemmed_rootname,
                            "login_key:s" => \$login_key,
                            "workspace:s" => \$workspace
                           );

if (!$opt_result || !defined($lemmed_rootname) || $lemmed_rootname eq "") {
    print "\nUSAGE:\n";
    print "build_match_cmds.pl -lemmed_rootname=<filename>\n\n";
    print "-lemmed_rootname  SDDS file produced by lem2sdds.  Required.\n\n";
    exit(1);
}


#Start elements for odd arcs and even arcs/BSYs
my $odd_arc_start = "D128";
my $even_arc_start = "D326";

#Electron mass for beta*gamma to MeV conversion
my $m_e = 0.51099891;

#Tolerance for optimization terms sene
#0.1 means within 10% of design, e.g.
my $sene_tol = 0.01;

#Max allowed betas, and tolerance for max
my $max_betax = 650;
my $max_betay = 650;
my $segt_tol = 100;

#Multiply min and max K1s by this to
#keep the quads off the rails.
#0.95 means leave a 5% margin.
my $quad_limit_fraction = 0.95;

my $pwd = $ENV{PWD};

#Run elegant on ${lemmed_rootname}.ele to make
#sure we have all the files we need
if (system("elegant ${lemmed_rootname}.ele")) {
    die("Failed to run elegant on ${lemmed_rootname}.ele: $!");
}

my $ced = new cedlib::CEDdb($login_key, $workspace);

foreach (qw(INJ ARC1 ARC2 ARC3 ARC4 ARC5 ARC6 ARC7 ARC8 ARC9 ARCA
            HALLD BSY2 BSY4 BSY6 BSY8 BSYA
          )) {

    my $start_element;
    if ($_ =~ m/INJ/) {
        $start_element = "_BEG_";
    }
    
    if ($_ =~ m/ARC[13579]/ || $_ =~ m/HALLD/) {
        $start_element = $odd_arc_start;
    }

    if ($_ =~ m/ARC[2468A]/ || $_ =~ m/BSY/) {
        $start_element = $even_arc_start;
    }

    my $start_element_occurrence;
    switch ($_) {
        case /INJ/ {$start_element_occurrence = 1};
        case /[12]$/ {$start_element_occurrence = 1};
        case /[34]$/ {$start_element_occurrence = 2};
        case /[56]$/ {$start_element_occurrence = 3};
        case /[78]$/ {$start_element_occurrence = 4};
        case /[9A]$/ {$start_element_occurrence = 5};
        case /HALLD$/ {$start_element_occurrence = 6};
    }

    
    #Get the matching quads from CED
    my $ns = new cedlib::NameSet();
    $ns->push("Usage");
    $ns->push("S");
    
    my $fs = new cedlib::FilterSet();

    my $tf = new cedlib::TypeFilter("Quad");
    $fs->push($tf);

    my $pf = new cedlib::PropertyFilter("Usage = 'Matching'");
    $fs->push($pf);

    my $zone;
    switch ($_) {
        case /INJ/ {$zone = "INJ-L"};
        
        case /ARC[13579]/ {$zone = $_;
                           $zone =~ s/ARC//;
                           $zone .= "S";
                          };
        
        case /ARC[2468A]/ {$zone = $_;
                           $zone =~ s/ARC//;
                           $zone .= "Srecirc";
                          };
        
        case /BSY[2468A]/ {$zone = $_;
                           $zone =~ s/BSY//;
                           $zone .= "T";
                          };
        case /HALLD/ {$zone = "BE"
                     };
    }


    
    my $zf = new cedlib::ZoneFilter($zone);
    if ($_ =~ m/HALLD/) {
        $zf->AddZone($ced, "BT");
    }
    $fs->push($zf);

    my $inv = new cedlib::Inventory($ced, $fs, $cedlib::InvSingle, "S", $ns);

    my @knobs = ();
    for (my $i = 0; $i < $inv->Vector()->size(); ++$i) {
        push(@knobs, $inv->Vector()->get($i)->swig_m_name_get());
    }

    
    open(ELE, ">", $_."MATCH.ele")
      or die("Failed to open ${_}MATCH.ele for writing: $!");
             
    print ELE "&run_setup\n";

    #The BSY lines aren't part of IHD, so we use
    #the .lte files from baseline
    if ($_ =~ m/INJ/) {
        print ELE "\tlattice=${lemmed_rootname}_matched.lte,\n";
    }
    
    if ($_ =~ m/ARC/ || $_ =~ m/HALLD/) {
        print ELE "\tlattice=${lemmed_rootname}_matched.lte,\n";
    } elsif ($_ =~ m/BSY/) {
        print ELE "\tlattice=../${_}.lte,\n";
    }
    
    #Set the p_central_mev
    my $cmd = "sddsprocess -match=col,ElementName=${start_element} ";
    $cmd .= "-filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ";
    $cmd .= "${lemmed_rootname}.cen -pipe=out | sdds2stream -pipe=in -col=pCentral";
    my $p_central_mev = `$cmd`;
    chomp($p_central_mev);
    $p_central_mev *= $m_e;    
    print ELE "\tp_central_mev=${p_central_mev},\n";
    
    print ELE "\tuse_beamline=${_}\n";
    print ELE "\tparameters=%s.parms\n";
    print ELE "\tcentroid=%s.cen\n";
    print ELE "&end\n\n";

    #Set the match point element
    if ($_ =~ m/ARC/) {
        my $arc = $_;
        $arc =~ s/ARC//;
        #my $match_elem = "IHA".$arc."E01";
        my $match_elem = $knobs[scalar(@knobs) -1];

        print ELE "&insert_elements name=${match_elem}, ";
        print ELE "element_def=\"${_}M: MARK, FITPOINT=1\" &end\n\n";

        if (system("cd .. ; elegant ${_}.ele ; cd ${pwd}")) {
            die("elegant ../${_}.ele failed");
        }
        
        print ELE "&rpn_load\n";
        print ELE "\ttag=SMATCH,\n";
        print ELE "\tfilename=../${_}.twi,\n";
        print ELE "\tmatch_column=ElementName,\n";
        print ELE "\tmatch_column_value=${match_elem},\n";
        print ELE "\tmatching_row_number=0\n";
        print ELE "&end\n\n";
    }

    if ($_ =~ m/INJ/) {
        my $match_elem = "_BEG_";

        if (system("cd .. ; elegant NL.ele ; cd ${pwd}")) {
            die("elegant ../NL.ele failed");
        }

        print ELE "&rpn_load\n";
        print ELE "\ttag=SMATCH,\n";
        print ELE "\tfilename=../NL.twi,\n";
        print ELE "\tmatch_column=ElementName,\n";
        print ELE "\tmatch_column_value=${match_elem},\n";
        print ELE "\tmatching_row_number=0\n";
        print ELE "&end\n\n";

    }

    if ($_ =~ m/HALLD/) {
        my $match_elem = "IHA5C00";
        
        print ELE "&insert_elements name=${match_elem}, ";
        print ELE "element_def=\"${_}M: MARK, FITPOINT=1\" &end\n\n";

        if (system("cd .. ; elegant HALLD.ele ; cd ${pwd}")) {
            die("elegant ../HALLD.ele failed");
        }

        print ELE "&rpn_load\n";
        print ELE "\ttag=SMATCH,\n";
        print ELE "\tfilename=../HALLD.twi,\n";
        print ELE "\tmatch_column=ElementName,\n";
        print ELE "\tmatch_column_value=${match_elem},\n";
        print ELE "\tmatching_row_number=0\n";
        print ELE "&end\n\n";
    }

    #For BSY segments, load the matched settings for the arc
    if ($_ =~ m/BSY/) {
        my $arc = $_;
        $arc =~ s/BSY//;
        print ELE "&load_parameters filename=ARC${arc}MATCH.parms, allow_missing_elements=1, allow_missing_parameters=1 &end\n\n";
    }
    
    #Make sure SR effects are turned on
    print ELE "&alter_elements name=* item=ISR value=1 type=CSBEND &end\n";
    print ELE "&alter_elements name=* item=ISR value=1 type=KQUAD &end\n";
    print ELE "&alter_elements name=* item=SYNCH_RAD value=1 type=CSBEND &end\n";
    print ELE "&alter_elements name=* item=SYNCH_RAD value=1 type=KQUAD &end\n";
    print ELE "&alter_elements name=* item=USE_RAD_DIST value=1 type=CSBEND &end\n\n";

    #Provide an option to set intial quad settings
    print ELE "!!Sometimes it helps to set different starting setpoints if\n";
    print ELE "!!the match doesn't converge\n";
    my $count = 0;
    foreach my $knob (@knobs) {
        if ($count == 0) {
            print ELE "&alter_elements name=${knob} item=K1 value=0 &end\n";
            $count++;
        } else {
            print ELE "!&alter_elements name=${knob} item=K1 value=0 &end\n";
        }
    }
    print ELE "\n";
    
    #Set the input Twiss
    print ELE "&twiss_output\n";
	print ELE "\tmatched=0,\n";
    print ELE "\tradiation_integrals=1,\n"; 
    print ELE "\tbeta_x=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=betax}\",\n";
    print ELE "\talpha_x=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=alphax}\",\n";
    print ELE "\teta_x=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=etax}\",\n";
    print ELE "\tetap_x=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=etaxp}\",\n";
    print ELE "\tbeta_y=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=betay}\",\n";
    print ELE "\talpha_y=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=alphay}\",\n";
    print ELE "\teta_y=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=etay}\",\n";
    print ELE "\tetap_y=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.twi -pipe=out |sdds2stream -pipe=in -col=etayp}\",\n";
    print ELE "&end\n\n";

    print ELE "&run_control n_steps=1 &end\n\n";

    #Optimization commands
    print ELE "&optimization_setup\n";
    print ELE "\tbalance_terms=1,\n";
    print ELE "\trestart_worst_term_factor=2,\n";
    print ELE "\tn_evaluations=500000,\n";
    print ELE "\tn_passes=20000,\n";
    print ELE "\ttolerance=1e-16,\n";
    print ELE "\tn_restarts=6,\n";
    print ELE "\tinclude_simplex_1d_scans=1,\n";
    print ELE "\tlog_file=%s.log\n";
    print ELE "&end\n\n";

    #Set the &optimization_variables
    foreach my $quad (@knobs) {
        #Set the tuning limits such that we don't exceed 95% of the quad
        #capacity
        my ($lower_lim, $upper_lim) = DataCollector::minmaxK1(magnet => $quad,
                                                              energy => $p_central_mev,
                                                              login_key => $login_key,
                                                              workspace => $workspace 
                                                             );
        $lower_lim *= $quad_limit_fraction;
        $upper_lim *= $quad_limit_fraction;

        #Everywhere except INJ, each quad that ends with 'A' is a covariable
        #that gets adjust with its 'parent' as a pair.
        if (${quad} !~ m/A$/ || $_ =~ m/INJ/) {
            print ELE "&optimization_variable name=${quad}, item=K1, ";
            print ELE "lower_limit=${lower_lim}, upper_limit=${upper_lim}, ";
            print ELE "force_inside=1 ";
            print ELE "&end\n";
        } else {
            my $parent_quad = $quad;
            $parent_quad =~ s/A$//;
            print ELE "&optimization_covariable name=${quad}, item=K1, ";
            print ELE "equation=\"${parent_quad}.K1\" &end\n";
        }
    }
    
    print ELE "\n";
    
    if ($_ =~ m/INJ/) {
        foreach my $term (qw(betax alphax betay alphay)) {
            print ELE "&optimization_term term=\"${term} SMATCH.${term} SMATCH.${term} ${sene_tol} 0.1 * * sene\" &end\n";
        }
        
    } elsif ($_ =~ m/ARC/ || $_ =~ m/HALLD/) {
        foreach my $term (qw(betax alphax betay alphay)) {
            print ELE "&optimization_term term=\"${_}M#1.${term} SMATCH.${term} SMATCH.${term} ${sene_tol} * sene\" &end\n";
        }
        
    } elsif ($_ =~ m/BSY/) {
        print ELE "&optimization_term term=\"betax 20 ".(20 * $sene_tol)." sene\" &end\n";
        print ELE "&optimization_term term=\"alphax 0 ${sene_tol} sene\" &end\n";
        print ELE "&optimization_term term=\"betay 20 ".(20 * $sene_tol)." sene\" &end\n";
        print ELE "&optimization_term term=\"alphay 0 ${sene_tol} sene\" &end\n";
    }
    
    print ELE "!&optimization_term term=\"max.betax ${max_betax} ${segt_tol} segt\" &end\n";
    print ELE "!&optimization_term term=\"max.betay ${max_betay} ${segt_tol} segt\" &end\n\n";
    
    #Set the input bunched_beam parameters
    print ELE "&bunched_beam\n";
	print ELE "\tn_particles_per_bunch=1,\n";
    print ELE "\temit_x=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.sig -pipe=out |sdds2stream -pipe=in -col=ex}\",\n";
    print ELE "\temit_x=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.sig -pipe=out |sdds2stream -pipe=in -col=ey}\",\n";
    print ELE "\tsigma_dp=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.sig -pipe=out |sdds2stream -pipe=in -col=Sdelta}\",\n";
    print ELE "\tsigma_s=\"{sddsprocess -match=col,ElementName=${start_element} -filter=col,ElementOccurence,${start_element_occurrence},${start_element_occurrence} ${lemmed_rootname}.sig -pipe=out |sdds2stream -pipe=in -col=Ss}\",\n";
    print ELE "\tuse_twiss_command_values=1,\n";
	print ELE "\tdistribution_type[0]=3*\"gaussian\",\n";
	print ELE "\tdistribution_cutoff[0]=3*3,\n";
	print ELE "\tenforce_rms_values[0]=1,1,1\n";
    print ELE "&end\n\n";

    print ELE "&optimize &end\n";

    if ($_ !~ m/BSY/) {
        print ELE "&save_lattice filename=${lemmed_rootname}_matched.lte &end\n";
    }
    
    close(ELE);
}

print "NEXT STEP:  To run all the matches:\n\n";
print "./match_all.pl -lemmed_rootname=${lemmed_rootname}\n\n";
