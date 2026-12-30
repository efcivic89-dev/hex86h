import sys
sys.path.insert(0,'/tmp/claude-0/s/692041324091/scratchpad/bl')
import assets
from vlib import *
import os
o='/home/claude/hex86h/godot/assets/m3d/'; os.makedirs(o,exist_ok=True)
J={'house0':lambda:assets.house2.build_house(3),'house1':lambda:assets.house2.build_house(11),'house2':lambda:assets.house2.build_house(27),'house3':lambda:assets.house2.build_house(42),
'tomb':lambda:assets.tomb(1),'grave0':lambda:assets.grave(0,1),'grave1':lambda:assets.grave(1,2),'grave2':lambda:assets.grave(2,3),'lamp':assets.lamp,'cart':lambda:assets.cart(1),
'tree0':lambda:assets.dead_tree(1),'tree1':lambda:assets.dead_tree(2),'tree2':lambda:assets.dead_tree(5),'church':lambda:assets.church(7),'tower':lambda:assets.tower(3)}
for n,f in J.items():
    reset(); f(); export_glb(o+n+'.glb'); print('OK',n, os.path.getsize(o+n+'.glb'))
