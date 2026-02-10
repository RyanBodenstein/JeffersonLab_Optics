#!/usr/bin/env perl
BEGIN {
    unshift(@INC, "/cs/prohome/apps/e/eDT/pro/lib");
}

use eDT;

use Data::Dumper;

use strict;
use warnings;

my $workspace = "setup_345";

my @inv = `ced -inventory -t Quad -p s K1 Length pCentral Usage -xcult -f2 -s s -r -wrkspc ${workspace} | grep -v '[12]L' | grep -v '^MQS' | grep -v 'MQ..M' | grep -v '[123][CHMP]'`;
chomp(@inv);

check(\@inv);

foreach (qw(HALLB1 HALLC2)) {
  @inv = `ced -inventory -t Quad -p s K1 Length pCentral Usage -xcult -f2 -s s -r -z ${_} -wrkspc ${workspace} | grep -v '^MQS' | grep -v 'MQ..M'`;
  chomp(@inv);
  check(\@inv);
}

sub check {
    my $ced = new cedlib::CEDdb("pro", $workspace);
    
    my @inv = @{$_[0]};
    foreach (@inv) {
        my ($quad, $s, $K1, $L, $pCentral, $usage)
          = split(' ', $_);

        $quad = (split('_', $quad))[0];

        eval {
            my $bdl = eDT::K1toBDL(K1 => $K1,
                                   length => $L,
                                   momentum => $pCentral
                                  );
            #print $quad."\n";
            my %fm = eDT::fieldMapToHash(magnet => $quad,
                                         ced => $ced
                                        );


            my $I = eDT::BDLtoI(field_map => \%fm,
                                bdl => $bdl
                               );

            if (abs($I) < 0.25) {
                print $quad."  ".$I."  ".$usage."\n";
            }

        };

        if ($@) {
            print $quad.": ".$@."\n";
        }
    }
}
