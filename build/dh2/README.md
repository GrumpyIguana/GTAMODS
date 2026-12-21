# DH2 source overlay

Based on 7d46c9ab. Apply src, display and traversal from this directory over those directories in a separate checkout of that revision. Run python traversal/build.py, build RhaiHook and rebuild DisplayFirst for the profile path. The launcher subtree records the installed script layout with machine-specific paths replaced by placeholders. Replace <PROFILE>, <GAME> and <CACHE> before use, including the loader base in DisplayFirst.cpp.

Uses the separately installed dreddsy/GTA-6-Webshooters 1.0.5 animation slots. Requires the local runtime, reset save, patched game data, Music.txt and web-thwip.wav. No game files, music or third-party mod binaries are included.
