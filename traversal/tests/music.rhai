s.allowOrbit=true;s.loading=true;
s.musicTick(1.0);s.musicTick(6.0);
if s.musicLast!="" {throw "intro"; }
s.loading=false;s.musicTick(7.0);
s.loading=true;s.musicTick(9.0);
s.loading=false;s.musicTick(10.0);s.musicTick(12.0);
if s.musicLast!="" {throw "early music"; }
s.musicTick(12.6);
s.loading=true;s.musicTick(13.0);
if s.musicLast!="calm" {throw "start";}
s.wanted=true;s.musicTick(12.0+2.0);
if s.musicLast!="police" {throw "pursuit";}
s.wanted=false;s.musicTick(12.0+9.5);
if s.musicLast!="police" {throw "early";}
s.musicTick(12.0+10.1);
if s.musicLast!="calm" {throw "resume";}
s.fighting=true;s.cast="RELEASE";s.musicTick(12.0+11.0);
if s.musicLast!="calm" {throw "non-police interruption";}
s.arrest=true;s.musicTick(12.0+12.0);
if s.musicLast!="police" {throw "arrest";}
s.arrest=false;s.musicTick(12.0+20.3);
if s.musicLast!="calm" {throw "second restart";}
"music transitions passed"
