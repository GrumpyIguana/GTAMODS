for pair in [[false,0],[true,1],[true,0],[true,0],[false,0],[true,1],[false,0]] {
    if s.sprayEvent(pair[0])!=pair[1] {throw "spray event";}
}
"spray ok"
