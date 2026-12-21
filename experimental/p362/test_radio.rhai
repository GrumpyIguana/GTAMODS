s.car=true;s.hasRadio=false;s.station=1;
s.musicTick(33.0);if s.musicLast!="calm" {throw "no radio";}
s.hasRadio=true;s.station= -1;s.musicTick(33.5);if s.musicLast!="calm" {throw "off";}
s.station=0;s.musicTick(34.0);if s.musicLast!="radio" {throw "station zero";}
s.station=10;s.musicTick(34.2);if s.musicLast!="radio" {throw "retuning";}
s.station=3;s.musicTick(34.5);s.car=false;s.musicTick(34.7);
if s.musicLast!="calm" {throw "exit";}
s.car=true;s.musicTick(35.0);s.station=10;s.musicTick(36.0);
if s.musicLast!="calm" {throw "radio off in car";}
s.station=4;s.wanted=true;s.musicTick(37.0);s.car=false;s.wanted=false;s.musicTick(38.0);
if s.musicLast!="police" {throw "pursuit should stay muted";}
s.car=true;s.musicTick(46.0);if s.musicLast!="radio" {throw "police cleared with radio on";}
s.car=false;s.musicTick(47.0);if s.musicLast!="calm" {throw "resume after both";}
"radio and police transitions OK"