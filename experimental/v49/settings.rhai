// Highline 3.0. SI units, +Z up. The normal run has no automatic assistance.
fn swingSettings() {
    #{audit:true,softAim:false,tracking:0.0,accelRamp:0.0,stopAccel:0.0,cruise:43.0,bend:0.0,turnLimit:0.30,ratchet:false,depart:false,mass:80.0, gravity:9.81, hz:120.0, pullStrength:30.0, minLength:2.0,
      steering:10.0, dive:9.0, damping:0.0, autoAim:false, autoForward:0.0,
      autoUp:0.0, elasticity:0.0, assist:false, showHud:false,
      velocityScale:0.23, forceScale:0.003, bodyRadius:0.39, halfHeight:0.91}
}
fn checkSettings(c) {
    // An elastic rope, auto launch or automatic thrust would change the
    // physical model. Reject incompatible settings instead of ignoring them.
    c.mass>0.0 && c.gravity>=0.0 && c.pullStrength>=0.0 && c.minLength>=0.20
    && c.hz>=60.0 && c.hz<=240.0 && c.damping>=0.0 && c.steering>=0.0
    && c.dive>=0.0 && c.autoUp==0.0 && c.autoForward==0.0 && c.elasticity==0.0
    && c.bodyRadius>0.0 && c.halfHeight>=c.bodyRadius
}

fn playSettings(){let c=swingSettings();c.depart=true;c.ratchet=true;c.bend=16.0;c.softAim=true;c.tracking=1.15;c.accelRamp=0.17;c.stopAccel=34.0;c}
