import bpy, sys, os, math, numpy as np
from mathutils import Vector
D, out, names = sys.argv[1], sys.argv[2], sys.argv[3].split(',')
px = int(os.environ.get('PX', 260)); tiles = []
for n in names:
    bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene
    try: bpy.ops.import_scene.gltf(filepath=f'{D}/{n}.glb')
    except Exception as e: print('no', n); tiles.append(np.zeros((px, px, 3))); continue
    ob = [o for o in s.objects if o.type == 'MESH' and o.name != 'Icosphere'][0]; m = bpy.data.materials.new('m'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    def tx(k, cs):
        t = nt.nodes.new('ShaderNodeTexImage'); f = f'{D}/{n}_{k}.png'; f = f if os.path.exists(f) else f'{D}/{n}_{k}.webp'; t.image = bpy.data.images.load(f); t.image.colorspace_settings.name = cs; return t
    a, nn, p = tx('a', 'sRGB'), tx('n', 'Non-Color'), tx('p', 'Non-Color'); L = nt.links.new; L(a.outputs[0], b.inputs['Base Color']); nm = nt.nodes.new('ShaderNodeNormalMap'); L(nn.outputs[0], nm.inputs[1]); L(nm.outputs[0], b.inputs['Normal']); sp = nt.nodes.new('ShaderNodeSeparateColor'); L(p.outputs[0], sp.inputs[0]); L(sp.outputs[1], b.inputs['Roughness']); L(a.outputs[0], b.inputs['Emission Color']); mu = nt.nodes.new('ShaderNodeMath'); mu.operation = 'MULTIPLY'; mu.inputs[1].default_value = 3; L(sp.outputs[0], mu.inputs[0]); L(mu.outputs[0], b.inputs['Emission Strength']); ob.data.materials.clear(); ob.data.materials.append(m)
    arm = [o for o in s.objects if o.type == 'ARMATURE']
    an = os.environ.get('ANIM')
    if arm and arm[0].animation_data:
        for tr in arm[0].animation_data.nla_tracks: tr.mute = True
        ac = [x for x in bpy.data.actions if x.name.split('_')[0].split('.')[0] == (an or 'idle')]
        if ac: arm[0].animation_data.action = ac[0]; 
        if ac and hasattr(arm[0].animation_data, 'action_slot') and ac[0].slots: arm[0].animation_data.action_slot = ac[0].slots[0]
        s.frame_set(int(os.environ.get('FR', 10)))
    dg = bpy.context.evaluated_depsgraph_get(); e = ob.evaluated_get(dg); co = np.array([e.matrix_world @ v.co for v in e.data.vertices]); lo, hi = co.min(0), co.max(0); c = Vector((lo + hi) / 2); r = max(hi - lo) * .62
    cam = bpy.data.cameras.new('c'); cam.type = 'ORTHO'; cam.ortho_scale = r * 2; co_ = bpy.data.objects.new('c', cam); s.collection.objects.link(co_); d = Vector((.55, -1, .42)).normalized(); co_.location = c + d * 8; co_.rotation_euler = d.to_track_quat('Z', 'Y').to_euler(); s.camera = co_
    for v, en, cl in (((.6, -1, 1.2), 3.4, (1, .93, .85)), ((-1, .6, .7), 3.0, (.5, .65, 1))): l = bpy.data.lights.new('l', 'SUN'); l.energy = en; l.color = cl; lo_ = bpy.data.objects.new('l', l); lo_.rotation_euler = Vector(v).to_track_quat('Z', 'Y').to_euler(); s.collection.objects.link(lo_)
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.06, .065, .08, 1)
    s.render.engine = 'CYCLES'; s.cycles.samples = 12; s.cycles.use_denoising = False; s.cycles.max_bounces = 2; s.render.resolution_x = s.render.resolution_y = px; s.render.filepath = '/tmp/_p.png'; s.view_settings.view_transform = 'Standard'; bpy.ops.render.render(write_still=True)
    import cv2; im = cv2.imread('/tmp/_p.png')[..., :3]; cv2.putText(im, n[2:], (4, px - 6), 0, .42, (255, 255, 255), 1); tiles.append(im)
import cv2
w = int(os.environ.get('COLS', 6)); rows = []
while len(tiles) % w: tiles.append(np.zeros((px, px, 3)))
cv2.imwrite(out, np.vstack([np.hstack(tiles[i:i + w]) for i in range(0, len(tiles), w)]))
