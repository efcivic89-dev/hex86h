import sys
sys.path.insert(0,'/tmp/claude-0/s/692041324091/scratchpad/bl')
import beastlib as B
from beastlib import *
import mathutils
which=sys.argv[sys.argv.index('--')+1]
arm=getattr(B,'build_'+which)(); getattr(B,'anim_'+which)(arm)
sc=bpy.context.scene
setup_scene(400,400,12)
cam=sc.camera; cam.data.ortho_scale=2.6
cam.location=(3.5,-3.5,2.4); cam.rotation_euler=(mathutils.Vector((0,0,0.6))-cam.location).to_track_quat('-Z','Y').to_euler()
for name,frame in (('idle',1),('walk',5),('attack',7),('death',30)):
    arm.animation_data.action=bpy.data.actions[name]
    sc.frame_set(frame)
    sc.render.filepath='/tmp/claude-0/s/692041324091/scratchpad/bl/out/a2_%s_%s.png'%(which,name)
    bpy.ops.render.render(write_still=True)
