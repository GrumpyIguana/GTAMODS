// Highline 4.4-L4 locking winch. SI units, +Z up.
fn swingSettings() {
    #{customCollisionPrevention:false, mass:80.0, gravity:9.81, hz:120.0, maximumReelSpeed:12.0, reelAcceleration:20.0, minLength:2.0,
      steering:10.0, dive:9.0, damping:0.0, autoAim:false, autoForward:0.0,
      autoUp:0.0, elasticity:0.0, assist:false, showHud:false,
      velocityScale:0.23, forceScale:0.003, bodyRadius:0.39, halfHeight:0.91}
}
fn checkSettings(c) {
    // An elastic rope, auto launch or automatic thrust would change the
    // physical model. Reject incompatible settings instead of ignoring them.
    c.mass>0.0 && c.gravity>=0.0 && c.maximumReelSpeed>0.0 && c.reelAcceleration>0.0 && c.minLength>=0.20
    && c.hz>=60.0 && c.hz<=240.0 && c.damping>=0.0 && c.steering>=0.0
    && c.dive>=0.0 && c.autoUp==0.0 && c.autoForward==0.0 && c.elasticity==0.0
    && c.bodyRadius>0.0 && c.halfHeight>=c.bodyRadius
}
