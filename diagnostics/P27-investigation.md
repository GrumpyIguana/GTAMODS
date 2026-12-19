# P27 flight controller

## Angular control and animation support

Game build 1794606036 exposes SET_ENTITY_ANGULAR_VELOCITY(Entity, Vector3). GET_ENTITY_ROTATION_VELOCITY and GET_ENTITY_QUATERNION have Vector3 first parameters in the local SDK, so the controller skips both. It estimates world angular velocity from consecutive entity basis vectors using GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS. Samples with invalid axes, ambiguous rotations or long gaps cannot drive correction. The root up vector provides a tilt estimate. There is no measured spine or pelvis orientation in these records.

The angular controller uses a damped rotation error and limits command changes to 32 rad/s². It runs in reported flight or falling, with correction reserved for ragdoll or rapid spin. It never sets root rotation, changes gravity, clears tasks or writes linear velocity. Contact or native task behavior could still couple rotation to translation. A native accepting an entity handle does not prove it drives a ragdoll skeleton.

SET_IK_TARGET and GET_PED_BONE_COORDS support the existing hand paths. Animation dictionary functions, forced motion states, skydive and parachute tasks exist. No verified root-motion-independent airborne clip, individual joint drive or active ragdoll pose API was found. P27 uses body-relative hand targets, leaves the head, pelvis, knees and legs under native control, and retains the S2 traversal solver and S3 hand tracking.

## Evidence from P26

The early S2 excerpt shows 0/298 ragdoll frames. A later sample from the installed S2 script showed 13,983/14,398. The S1 and S2 paths use the same ragdoll query. The existing attachment code temporarily blocks ragdoll on upright airborne catches, then restores permission at release. A catch during an existing ragdoll does not follow that branch. This is a plausible contributor, not a proven explanation. The old summaries omit the branch state. Non-ragdoll flight is possible. Reliable takeoff without ragdoll in all conditions is unproven.

From 00:12:12.557 to 00:12:15.304 the first release reached 46.99 m/s. The fall changed vertical velocity from -21.60 to -31.06 m/s. The last catch reduced speed from 52.02 to 51.98 m/s. For a torque-free, taut line, 34.01 to 21.68 m implies a 1.57x tangential multiplier, about 81.5 m/s from the initial tangent alone. The pre-lock outgoing sample at 00:12:15.217 was already 90.776 m/s. The RT release 87 ms later was 90.778 m/s. The velocity vector turned sharply while speed barely changed. The recorded kinetic energy increase from catch to release was about 222 kJ for 80 kg. P26 had eight shortfalls and one stall here, but no per-step work, impact or reconciliation breakdown. The overlapping display window cannot locate a particular slow frame within that sequence.

## Manual comparison

Use the existing script-data/highline.json file. Preserve mode and switchId. Change profileId to a new value with each update. Independent boolean keys are bodyStabilization, airbornePosing, cameraSmoothing, winchTuning and bodyTelemetry. The first three and telemetry default on. Winch tuning defaults off. F8 still controls arm IK. Optional tuning limits powered airborne drum demand based on estimated tension, with no world speed clamp.

HL27 rows use the field order printed at startup. Button bits are RT 1, A 2, LT 4. Times use monotonic seconds. Frame duration uses milliseconds, pose cost microseconds, and root tilt radians. Empty values mean unavailable. Requested velocity is absent during ordinary freefall. The brace flag records the existing temporary ragdoll block. Energy in joules is summed between rows, in the anchor frame for moving pins. Work estimates cover the contracting line, nongravity forces, setup changes, passive capture, and velocity reconciliation. Residual is the difference between kinetic change and estimated work before contacts. It includes integration and work approximation error, not proof of free energy. Native collisions and car tow forces are not separately metered. Compare the estimated angular rate with the request on subsequent frames to determine actual engine response.
