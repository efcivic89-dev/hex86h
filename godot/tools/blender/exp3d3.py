import sys
sys.path.insert(0,'/tmp/claude-0/s/692041324091/scratchpad/bl')
import assets
from vlib import *
import os
o='/home/claude/hex86h/godot/assets/m3d/'
for n,f in assets.JOBS3.items():
    try:
        reset(); f(); export_glb(o+n+'.glb'); print('OK',n,os.path.getsize(o+n+'.glb'))
    except Exception as e:
        import traceback; traceback.print_exc(); print('FAIL',n)
