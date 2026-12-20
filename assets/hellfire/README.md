# Hellfire • Solar Shot visual upgrade

Keep the current wind-up, palm attachment, release event, aiming, projectile physics, impact logic and traversal unchanged. These are source textures for the existing effect. No game code is installed by this pack.

## Art and source credits

All four files are derived from or distributed with CC0 1.0 assets. [License](https://creativecommons.org/publicdomain/zero/1.0/)

* [Lava 002 by ambientCG](https://ambientcg.com/view?id=Lava002) — core.jpg and emission.jpg. Matched 512 × 512 color and emission maps resampled from the [1K JPG archive](https://ambientcg.com/get?file=Lava002_1K-JPG.zip).
* [Magic Fire Loop 02 by Ammar Khan / CGHEVEN](https://cgheven.com/assets/magic-fire-loop-02-front-flipbooks-4x6-8x8) — charge.jpg, public 1600 × 1600 preview atlas, 8 × 8, 200 pixels per frame. Additive over black, no alpha.
* [Flamethrower 07 by Ammar Khan / CGHEVEN](https://cgheven.com/assets/flamethrower-07-front-flipbook-8x8) — burst.webp, public 1024 × 1024 preview atlas with alpha, 8 × 8, 128 pixels per frame. Both sheets use the lightweight web versions, not the full 4K downloads.

## Integration notes

1. Load once. Convert to a supported texture format at build time if useful. Sample atlases left to right, top to bottom with half-texel insets and no mip bleed. Advance by elapsed time.
2. Keep a dark, spherical basalt silhouette with slow rotating, UV-aligned molten fissures. Retain dark areas even at full charge. Use a few offset, animated flame wisps around the rim, sampling charge.jpg with additive blending. Suppress near-black JPEG noise. Avoid rectangular edges.
3. Synchronize a single burst.webp pass with the existing release. Draw a short tapering trail behind the actual projectile. Reuse existing particles for embers. Keep the silhouette readable at gameplay distance.
4. Preserve occlusion. Avoid per-frame decoding, camera changes, full-screen filters or extra physics. Fall back cleanly to current visuals if texture loading fails.
5. Check daylight, night, tap, full charge and airborne throws manually. Check release alignment and effects behind buildings. No automated gameplay.
