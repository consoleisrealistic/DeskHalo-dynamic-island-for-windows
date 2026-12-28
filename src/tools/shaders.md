# Shaders

`island/qml/fx/*.frag.qsb` hold compiled Direct3D code (DXBC). If they held HLSL text, Windows would compile it on the first
use: `pet.frag` alone took 12.8 s that way and the app stood still.

After a change to a `.frag`, on Windows with the SDK (it brings `fxc`):

    pyside6-qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -c -o x.frag.qsb x.frag

`pyside6-qsb -d x.frag.qsb` must list `DXBC 50` and not `HLSL 50`.
