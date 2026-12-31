"""敵の顔の小さな絵（情報の枠の中に出す）を、ゲームの3Dモデルから撮って1枚にまとめる"""
import sys, os, re, math; sys.path.insert(0, '/home/claude/bl')
from sc import *
from math import sin, cos, pi
from PIL import Image
G = '/home/claude/hex86h/godot'; D = G + '/assets/m4'; T = '/home/claude/film/faces'; os.makedirs(T, exist_ok=True); Z = 112
ns = re.findall(r'^\t"([a-z_0-9]+)": \{"n"', open(G + '/mondata.gd').read(), re.M); ns = [n for n in ns if os.path.exists('%s/%s.glb' % (D, n))] + ['boss_%d' % i for i in range(1, 19)] + ['boss_cow', 'boss_ghost']
def one(nm):
    reset(); s = bpy.context.scene; s.render.engine = 'CYCLES'; [c.remove(x) for c in (bpy.data.images, bpy.data.materials, bpy.data.actions) for x in list(c)]
    bpy.ops.import_scene.gltf(filepath='%s/%s.glb' % (D, nm)); arm = next((o for o in bpy.data.objects if o.type == 'ARMATURE'), None); ms = []
    for o in list(bpy.data.objects):
        if o.name.startswith('Ico'): bpy.data.objects.remove(o)
        elif o.type == 'MESH': ms.append(o)
    m = bpy.data.materials.new('p'); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    def I(x, cs): n = nt.nodes.new('ShaderNodeTexImage'); n.image = bpy.data.images.load('%s/%s_%s.webp' % (D, nm, x)); n.image.colorspace_settings.name = cs; return n
    a, n, p = I('a', 'sRGB'), I('n', 'Non-Color'), I('p', 'Non-Color'); nt.links.new(a.outputs[0], b.inputs['Base Color']); k = nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(n.outputs[0], k.inputs[1]); nt.links.new(k.outputs[0], b.inputs['Normal']); q = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(p.outputs[0], q.inputs[0]); nt.links.new(q.outputs[1], b.inputs['Roughness']); mr = nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value = .3; mr.inputs[2].default_value = .7; mr.inputs[4].default_value = 5; nt.links.new(q.outputs[0], mr.inputs[0]); nt.links.new(mr.outputs[0], b.inputs['Emission Strength']); nt.links.new(a.outputs[0], b.inputs['Emission Color']); [(o.data.materials.clear(), o.data.materials.append(m)) for o in ms]
    A = next((x for x in bpy.data.actions if x.name.startswith('idle')), None)
    if arm and A:
        arm.animation_data_create(); arm.animation_data.action = A
        if A.slots: arm.animation_data.action_slot = A.slots[0]
        for t in arm.animation_data.nla_tracks: t.mute = True
    s.frame_set(1); dg = bpy.context.evaluated_depsgraph_get(); v = np.concatenate([np.array([(o.evaluated_get(dg).matrix_world @ x.co)[:] for x in o.evaluated_get(dg).to_mesh().vertices]) for o in ms]); lo, hi = v.min(0), v.max(0); H = hi[2] - lo[2]; c = None
    if arm and 'head' in arm.pose.bones:
        pb = arm.pose.bones['head']; h, t = arm.matrix_world @ pb.head, arm.matrix_world @ pb.tail; c = np.array(h * .45 + t * .55); L = max((t - h).length, .16); r = L * 1.25; near = v[np.linalg.norm(v - c, axis=1) < L * 1.2]
        if len(near) > 30: c = c * .6 + near.mean(0) * .4
    if c is None: c = np.array([(lo[0] + hi[0]) / 2, lo[1], lo[2] + H * .62]); r = max(hi[0] - lo[0], H) * .36
    s.cycles.samples = 24; s.cycles.use_denoising = True; s.render.resolution_x = s.render.resolution_y = Z; s.render.film_transparent = False; s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Punchy'; s.view_settings.exposure = .3
    w = s.world; w.use_nodes = True; g = next((x for x in w.node_tree.nodes if x.type == 'BACKGROUND'), None) or w.node_tree.nodes.new('ShaderNodeBackground'); ou = next((x for x in w.node_tree.nodes if x.type == 'OUTPUT_WORLD'), None) or w.node_tree.nodes.new('ShaderNodeOutputWorld'); w.node_tree.links.new(g.outputs[0], ou.inputs[0]); g.inputs[0].default_value = (.055, .022, .020, 1); g.inputs[1].default_value = 1
    C = Vector(c); d = Vector((sin(.42), -cos(.42), .16)).normalized(); cd = bpy.data.cameras.new('c'); cd.type = 'ORTHO'; cd.ortho_scale = r * 2.5; co = bpy.data.objects.new('c', cd); co.location = C + d * 6; co.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(co); s.camera = co
    for u, e, cl, sz in (((1.4, -2.0, 1.6), 95, (1, .82, .62), .7), ((-1.8, .8, 1.2), 110, (.5, .65, 1), .8), ((-1.0, -2, -.4), 22, (1, .3, .2), 1)): l = bpy.data.lights.new('l', 'AREA'); l.energy = e; l.color = cl; l.size = sz; o = bpy.data.objects.new('l', l); o.location = C + Vector(u); o.rotation_euler = (-Vector(u)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o)
    s.render.image_settings.file_format = 'PNG'; s.render.filepath = '%s/%s.png' % (T, nm); bpy.ops.render.render(write_still=True)
for n in ns:
    if not os.path.exists('%s/%s.png' % (T, n)):
        try: one(n)
        except Exception as e: print('FAIL', n, e)
ns = [n for n in ns if os.path.exists('%s/%s.png' % (T, n))]; W = 16; o = Image.new('RGB', (W * 80, math.ceil(len(ns) / W) * 80))
for i, n in enumerate(ns): o.paste(Image.open('%s/%s.png' % (T, n)).convert('RGB').resize((80, 80), Image.LANCZOS), (i % W * 80, i // W * 80))
o.save(G + '/assets/hud/faces.webp', quality=86); open(G + '/facemap.gd', 'w').write('extends RefCounted\n## 敵の顔の絵の並び（portrait.py が作る。1つ80px・16列）\n\nconst L := [%s]\n' % ', '.join('"%s"' % n for n in ns)); print('FACES', len(ns), o.size)
