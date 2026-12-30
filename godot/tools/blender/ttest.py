import sys
sys.path.insert(0,'/tmp/claude-0/s/692041324091/scratchpad/bl')
import assets
from vlib import *
reset(); assets.dead_tree(1)
for o in bpy.context.scene.objects:
    if o.type=='MESH': print(o.name, tuple(round(v,2) for v in o.location), tuple(round(v,2) for v in o.dimensions))
