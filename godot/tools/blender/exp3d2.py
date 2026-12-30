import sys
sys.path.insert(0,'/tmp/claude-0/s/692041324091/scratchpad/bl')
import assets
from vlib import *
import os
o='/home/claude/hex86h/godot/assets/m3d/'
for n,f in {'loco':assets.loco,'coach':lambda:assets.coach(1),'station':assets.station,'track':assets.track_seg}.items():
    reset(); f(); export_glb(o+n+'.glb'); print('OK',n,os.path.getsize(o+n+'.glb'))
