#!/usr/bin/env perl
my $f=pop();
my $cmd="sddsplot -graph=line,vary -col=s,betax -col=s,betay -legend -yscale=id=1 $f -col=s,etax -col=s,etay -legend -yscale=id=2 $f";
system($cmd);
