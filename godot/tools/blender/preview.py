"""焼き込み済みglbをゲームに近い光で確認する"""
import sys, os; sys.path.insert(0, '/home/claude/bl')
from sc import *
def preview(names, out, D='/home/claude/hex86h/godot/assets/m4', acts=(('idle', 1),), res=360, yaw=(.5,), eyecol=(1, .25, .05), z=.9, ortho=2.25, pitch=.45):
    from PIL import Image
    tiles = []
    for nm in names:
        reset(); sc = bpy.context.scene; bpy.ops.import_scene.gltf(filepath='%s/%s.glb' % (D, nm)); obs = [o for o in bpy.data.objects if o.type == 'MESH' and not o.name.startswith('Ico')]; arm = next((o for o in bpy.data.objects if o.type == 'ARMATURE'), None)
        for o in bpy.data.objects:
            if o.name.startswith('Ico'): o.hide_render = True
        for ob in obs:
            m = bpy.data.materials.new('p'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; T = lambda s, cs: (lambda n: (setattr(n, 'image', bpy.data.images.load(('%s/%s_%s.png' if os.path.exists('%s/%s_%s.png' % (D, nm, s)) else '%s/%s_%s.webp') % (D, nm, s))), setattr(n.image.colorspace_settings, 'name', cs), n)[2])(nt.nodes.new('ShaderNodeTexImage'))
            a, n, p = T('a', 'sRGB'), T('n', 'Non-Color'), T('p', 'Non-Color'); nt.links.new(a.outputs[0], b.inputs['Base Color']); nm_ = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0], nm_.inputs[1]); nt.links.new(nm_.outputs[0], b.inputs['Normal']); s = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(p.outputs[0], s.inputs[0]); nt.links.new(s.outputs[1], b.inputs['Roughness']); nt.links.new(s.outputs[2], b.inputs['Metallic']); mu = nt.nodes.new('ShaderNodeMath'); mu.operation = 'MULTIPLY'; mu.inputs[1].default_value = 5; nt.links.new(s.outputs[0], mu.inputs[0]); nt.links.new(mu.outputs[0], b.inputs['Emission Strength']); b.inputs['Emission Color'].default_value = (*eyecol, 1); ob.data.materials.clear(); ob.data.materials.append(m)
        sc.world.use_nodes = True; bg = sc.world.node_tree.nodes.get('Background') or sc.world.node_tree.nodes.new('ShaderNodeBackground'); bg.inputs[0].default_value = (.05, .06, .1, 1); bg.inputs[1].default_value = 1
        for loc, e, col, sz in (((1.6, -2.2, 3.0), 170, (1, .8, .58), .7), ((-2.6, 1.6, 2.6), 200, (.45, .6, 1), 1.0), ((2.6, 1.8, 1.5), 70, (.6, .7, 1), 1)):
            l = bpy.data.lights.new('l', 'AREA'); l.energy = e; l.color = col; l.size = sz; o = bpy.data.objects.new('l', l); o.location = loc; o.rotation_euler = (Vector((0, 0, z)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o)
        bpy.ops.mesh.primitive_plane_add(size=12); g = bpy.context.object; gm = bpy.data.materials.new('g'); gm.use_nodes = True; gm.node_tree.nodes['Principled BSDF'].inputs[0].default_value = (.05, .045, .04, 1); g.data.materials.append(gm)
        cd = bpy.data.cameras.new('c'); cd.type = 'ORTHO'; cd.ortho_scale = ortho; co = bpy.data.objects.new('c', cd); bpy.context.collection.objects.link(co); sc.camera = co; sc.cycles.samples = 24; sc.cycles.use_denoising = True; sc.render.resolution_x = res; sc.render.resolution_y = int(res * 1.2); sc.view_settings.view_transform = 'AgX'
        row = []
        for an, fr in acts:
            for y in yaw:
                if arm and an in bpy.data.actions or arm and any(a.name.startswith(an) for a in bpy.data.actions):
                    A = next(a for a in bpy.data.actions if a.name.startswith(an)); arm.animation_data_create(); arm.animation_data.action = A
                    if hasattr(arm.animation_data, 'action_slot') and A.slots: arm.animation_data.action_slot = A.slots[0]
                    for t in arm.animation_data.nla_tracks: t.mute = True
                sc.frame_set(fr); c = Vector((sin(y) * 6 * math.cos(pitch), -math.cos(y) * 6 * math.cos(pitch), z + 6 * sin(pitch))); co.location = c; co.rotation_euler = (Vector((0, 0, z)) - c).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = '/tmp/pv.png'; bpy.ops.render.render(write_still=True); row.append(Image.open('/tmp/pv.png').convert('RGB').copy())
        tiles.append(row)
    w, h = tiles[0][0].size; flat = [t for r in tiles for t in r]; cols = max(len(tiles[0]), min(6, len(flat)) if len(tiles[0]) == 1 else 0); W = Image.new('RGB', (w * cols, h * math.ceil(len(flat) / cols)))
    for i, t in enumerate(flat): W.paste(t, (i % cols * w, i // cols * h))
    W.save(out)
from math import sin
if __name__ == '__main__': preview(sys.argv[2].split(','), sys.argv[1])
