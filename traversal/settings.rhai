// Highline 4.4-L5-P33 locking winch. SI units, +Z up.
fn swingSettings() {
    #{bodyStabilization:true,airbornePosing:true,winchTuning:false,bodyTelemetry:true,
      bodyFrequency:4.0,angularAccel:32.0,maxTurnRate:3.5,winchPower:160000.0,winchAccel:110.0,
      eyeHeight:0.69, eyeFrequency:34.0, eyePrediction:0.004, mouseGain:0.13,
      firstPersonArms:true,webCastAnimation:true,enhancedWebRendering:true,
      windAudio:true,windVolume:0.42,webAudio:true,dynamicFov:true,accelerationEffects:true,firstPersonHellfire:true,
      eyeSpeedFov:true, eyeFov:75.0, eyeMaxFov:90.0,
      cameraSmoothing:true, customCamera:true, inputSmoothing:true, performanceLogging:true, diagnosticMode:false,
      steerOn:0.18, steerOff:0.10, steerTime:0.05, dropoutTime:0.075,
      pivotTime:0.092, turnTime:0.032, lookAhead:0.006, fovTime:0.14, turnAccel:72.0,
      hellfire:true, solarShot:true, solarCharge:2.0, solarRadius:0.18, solarMaxRadius:0.50,
      solarSpeed:54.0, solarMaxSpeed:90.0, solarLife:6.0, solarPower:3.0, solarMaxPower:7.5,
      handCannon:true, impactGore:true, controlledSwingPose:true, customCollisionPrevention:false, mass:80.0, gravity:9.81, swingGravity:14.7, releaseRiseKnee:18.0, releaseRiseRange:18.0, hz:120.0, launchSpeed:24.0, startReelSpeed:16.0, boostSeconds:0.16, approachBrake:27.0, approachGain:2.4, swingBudget:52.0, boostSpeed:42.0, boostAcceleration:180.0, baseReelSpeed:20.0, poweredAcceleration:100.0, maximumReelSpeed:18.0, reelAcceleration:40.0, minLength:2.0,
      steering:26.0, dive:90.0, damping:0.0, autoAim:false, autoForward:0.0,
      autoUp:0.0, elasticity:0.0, assist:false, showHud:false,
      velocityScale:0.23, forceScale:0.003, bodyRadius:0.39, halfHeight:0.91}
}
fn checkSettings(c) {
    // An elastic rope, auto launch or automatic thrust would change the
    // physical model. Reject incompatible settings instead of ignoring them.
    c.bodyFrequency>0.0 && c.angularAccel>0.0 && c.maxTurnRate>0.0 && c.winchPower>0.0 && c.winchAccel>0.0
    && c.steerOn>c.steerOff && c.steerOff>=0.0 && c.steerOn<1.0 && c.steerTime>0.0 && c.mass>0.0 && c.gravity>=0.0 && c.maximumReelSpeed>0.0 && c.reelAcceleration>0.0 && c.minLength>=0.20
    && c.hz>=60.0 && c.hz<=240.0 && c.damping>=0.0 && c.steering>=0.0
    && c.dive>=0.0 && c.autoUp==0.0 && c.autoForward==0.0 && c.elasticity==0.0
    && c.bodyRadius>0.0 && c.halfHeight>=c.bodyRadius
}
