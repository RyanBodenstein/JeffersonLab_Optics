#!/usr/bin/env perl
BEGIN {
    unshift(@INC, "/cs/prohome/apps/e/eDT/pro/lib");
}

use eDT;

use Tie::IxHash;
use Data::Dumper;
use List::MoreUtils qw(minmax);

use strict;
use warnings;

my $workspace = "OPS";
my $ced = new cedlib::CEDdb("pro", $workspace);

my %quads = ();
tie(%quads, 'Tie::IxHash');
  
foreach my $rootname (qw(ihdnodup_lem2sdds_1090_flat
                         BSY2MATCH BSY4MATCH BSY6MATCH BSY8MATCH BSYAMATCH
                         iha5lemmed_matched ihb5lemmed_matched ihc5lemmed_matched)) {

    my @parms = `sdds2stream ${rootname}.parms -col=ElementName,ElementType,ElementParameter,ParameterValue | grep QUAD | grep ' K1 ' | awk '{print \$1,\$4}'`;
    chomp(@parms);

    foreach (@parms) {
        my ($q, $k1) = split(' ',$_);
        #Exclude quads set by LEMi and LEM
        #and quads already seen
        if (!exists($quads{$q})
            && $q !~ m/MQS/ && $q !~ m/MQT/
            && $q !~ /[12]L/ && $q !~ m/0L05/
           ) {
            #Get the quad K1, momentum, and length to compute BDL, then compute current from
            #the CED field map
            $quads{$q}{NAME} = $q;
            $quads{$q}{K1} = $k1;

            $quads{$q}{pCentral} = `sdds2stream ${rootname}.cen -col=ElementName,pCentral | grep ${q} | awk '{print \$2*0.51099891}' | head -n1`;
            chomp($quads{$q}{pCentral});

            $quads{$q}{L} = `sdds2stream ${rootname}.parms -col=ElementName,ElementParameter,ParameterValue | grep ${q} | grep ' L ' | awk '{print \$3}' | head -n1`;
            chomp($quads{$q}{L});

            $quads{$q}{BDL} = eDT::K1toBDL(K1 => $quads{$q}{K1},
                                           momentum => $quads{$q}{pCentral},
                                           length => $quads{$q}{L}
                                          );
            eval {        
                my %fm = eDT::fieldMapToHash(magnet => $q,
                                             ced => $ced
                                            );

                ($quads{$q}{minI}, $quads{$q}{maxI}) = minmax(keys %fm);

                $quads{$q}{I} = eDT::BDLtoI(field_map => \%fm,
                                            bdl => $quads{$q}{BDL}
                                           );
            };

            #If the quad current is outside the min or max from the
            #field map, flag it here.
            if ($@ || $quads{$q}{I} > $quads{$q}{maxI} || $quads{$q}{I} < $quads{$q}{minI}) {
                $quads{$q}{OUT_OF_RANGE} = 1;
            } else {
                $quads{$q}{OUT_OF_RANGE} = undef;
            }
        }
    }
}

print "#NAME\tpCentral\tL\tK1\tBDL\tI\tminI\tmaxI\tOUT_OF_RANGE?\n";
foreach my $q (keys %quads) {
    print $quads{$q}{NAME}."\t";
    printf("%.3f\t", $quads{$q}{pCentral});
    printf("%.3f\t", $quads{$q}{L});
    printf("%.3f\t", $quads{$q}{K1});
    printf("%.3f\t", $quads{$q}{BDL});
    printf("%.3f\t", $quads{$q}{I});
    printf("%.3f\t", $quads{$q}{minI});
    printf("%.3f\t", $quads{$q}{maxI});
    if (defined($quads{$q}{OUT_OF_RANGE})) {
        print "OUT_OF_RANGE";
    }

    print "\n";
}
