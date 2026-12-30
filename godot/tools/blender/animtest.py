import sys
sys.path.insert(0,'/tmp/claude-0/s/692041324091/scratchpad/bl')
from charlib import *
import math
arm=build_human(); make_anims(arm)
for o in bpy.context.scene.objects:
    if o.name in ('w_shield','w_bow','cape','robe','hat_helm','hat_hood','hat_wizard','hat_wizard_brim','w_staff','w_staff_orb','w_dagger','w_axe_haft','w_axe_head','w_mace_haft','w_mace_head') or o.name.startswith(('hat_horn','wings','spikes','hat_skull','hat_mask','w_club')):
        o.hide_render=True
sc=bpy.context.scene
setup_scene(420,420,12)
cam=sc.camera; cam.data.ortho_scale=2.4*1.0
import mathutils
cam.location=(3.5,3.5,2.2); cam.rotation_euler=(mathutils.Vector((0,0,0.9))-cam.location).to_track_quat('-Z','Y').to_euler()
cam.data.shift_y=0
for name,frame in (('walk',7),('attack',10),('cast',15)):
    arm.animation_data.action=bpy.data.actions[name]
    sc.frame_set(frame)
    sc.render.filepath='/tmp/claude-0/s/692041324091/scratchpad/bl/out/anim_%s.png'%name
    bpy.ops.render.render(write_still=True)
print('DONE')
