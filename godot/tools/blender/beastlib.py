import sys, math
sys.path.insert(0, '/tmp/claude-0/s/692041324091/scratchpad/bl')
import charlib as C
from charlib import *
from mathutils import Matrix, Quaternion, Euler

def mk_arm(bones):
    C.BONES.clear(); C.BONES.update(bones); C.PARTS.clear()
    return C.make_armature()

def act2(arm, name, frames, keys):
    """keys: (bone, 'X'|'Y'|'Z' 世界軸の回転 / 'loc' 世界方向の移動, fn(t))"""
    a = bpy.data.actions.new(name); a.use_fake_user = True
    arm.animation_data_create(); arm.animation_data.action = a
    for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
    for f in range(frames + 1):
        t = f / frames
        per = {}
        for (bone, axis, fn) in keys:
            per.setdefault(bone, []).append((axis, fn(t)))
        for bone, items in per.items():
            pb = arm.pose.bones[bone]
            R = pb.bone.matrix_local.to_3x3()
            Rg = Matrix.Identity(3); loc = Vector((0, 0, 0))
            for axis, v in items:
                if axis == 'loc': loc += Vector(v)
                else:
                    ax = {'X': (1, 0, 0), 'Y': (0, 1, 0), 'Z': (0, 0, 1)}[axis]
                    Rg = Matrix.Rotation(v, 3, ax) @ Rg
            ql = (R.inverted() @ Rg @ R).to_quaternion()
            pb.rotation_quaternion = ql
            pb.location = R.inverted() @ loc
            pb.keyframe_insert('rotation_quaternion', frame=f + 1)
            pb.keyframe_insert('location', frame=f + 1)
    for pb in arm.pose.bones:
        pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    return a

sin = math.sin; pi = math.pi; T = 2 * pi

# ================= 四足獣 =================  前方=-Y
def build_beast():
    reset()
    B = {}
    B['hips'] = ((0, 0.30, 0.72), (0, 0.15, 0.74), None)
    B['spine'] = ((0, 0.15, 0.74), (0, -0.30, 0.80), 'hips')
    B['neck'] = ((0, -0.30, 0.80), (0, -0.48, 0.95), 'spine')
    B['head'] = ((0, -0.48, 0.95), (0, -0.78, 0.88), 'neck')
    B['jaw'] = ((0, -0.58, 0.86), (0, -0.82, 0.82), 'head')
    B['tail'] = ((0, 0.40, 0.76), (0, 0.80, 0.66), 'hips')
    B['tail2'] = ((0, 0.80, 0.66), (0, 1.15, 0.50), 'tail')
    for s, x in (('L', 1), ('R', -1)):
        for nm, y, par in (('f', -0.26, 'spine'), ('h', 0.30, 'hips')):
            X = 0.17 * x
            B[nm + 'up_' + s] = ((X, y, 0.72), (X, y, 0.38), par)
            B[nm + 'lo_' + s] = ((X, y, 0.38), (X, y, 0.04), nm + 'up_' + s)
    arm = mk_arm(B)
    fur = M('skin', (0.5, 0.4, 0.35)); hair = M('hair', (0.2, 0.15, 0.12)); bone = M('bone', (0.8, 0.78, 0.7)); eyeg = M('eyeg', (1, 0.7, 0.2)); lea = M('leather', (0.2, 0.1, 0.08))
    P = lambda o, b, n: C.part(o, b, arm, n)
    P(ball((0, 0.2, 0.78), 0.27, fur, (0.95, 1.5, 0.95), 3), 'hips', 'haunch')
    P(ball((0, -0.15, 0.82), 0.29, fur, (1.0, 1.4, 1.0), 3), 'spine', 'chest')
    P(ball((0, 0.0, 0.76), 0.25, hair, (0.95, 1.5, 0.9), 2), 'spine', 'belly')
    P(ball((0, -0.12, 1.0), 0.17, hair, (1.0, 1.9, 0.7), 2), 'spine', 'mane')
    P(ball((0, -0.34, 0.86), 0.2, fur, (1.0, 1.1, 1.2), 2), 'neck', 'neckb')
    P(ball((0, -0.56, 0.93), 0.17, fur, (1.0, 1.1, 0.95), 3), 'head', 'head')
    P(smooth_box((0, -0.74, 0.88), (0.13, 0.26, 0.11), fur, 0.03), 'head', 'snout')
    P(smooth_box((0, -0.70, 0.80), (0.11, 0.24, 0.04), lea, 0.01, 0), 'jaw', 'jawb')
    for x in (-1, 1):
        P(ball((0.07 * x, -0.66, 0.97), 0.022, eyeg, (1, 1, 1), 1), 'head', 'eye')
        P(capsule((0.1 * x, -0.52, 1.07), (0.14 * x, -0.48, 1.2), 0.05, 0.0, fur, 8), 'head', 'ear')
        P(capsule((0.04 * x, -0.80, 0.84), (0.04 * x, -0.80, 0.77), 0.014, 0.0, bone, 6), 'head', 'fang')
        P(capsule((0.14 * x, -0.50, 1.04), (0.34 * x, -0.50, 1.22), 0.04, 0.0, bone, 8), 'head', 'horns_' + ('L' if x > 0 else 'R'))
    P(ball((0, -0.18, 1.14), 0.2, fur, (1, 1, 1), 2), 'spine', 'hump')
    P(capsule((0, 0.38, 0.76), (0, 0.80, 0.66), 0.07, 0.05, fur), 'tail', 'tail')
    P(capsule((0, 0.80, 0.66), (0, 1.15, 0.50), 0.05, 0.015, hair), 'tail2', 'tail2')
    for s, x in (('L', 1), ('R', -1)):
        for nm, y, up in (('f', -0.26, 0.075), ('h', 0.30, 0.09)):
            X = 0.17 * x
            P(capsule((X, y, 0.74), (X, y, 0.38), up, 0.05, fur), nm + 'up_' + s, 'ulegm')
            P(ball((X, y, 0.38), 0.055, fur), nm + 'up_' + s, 'kneem')
            P(capsule((X, y, 0.38), (X, y, 0.06), 0.045, 0.035, hair), nm + 'lo_' + s, 'llegm')
            P(smooth_box((X, y - 0.04, 0.025), (0.09, 0.16, 0.05), lea, 0.015), nm + 'lo_' + s, 'pawm')
            for k in (-1, 0, 1):
                P(capsule((X + 0.03 * k, y - 0.1, 0.03), (X + 0.03 * k, y - 0.16, 0.012), 0.012, 0.0, bone, 5), nm + 'lo_' + s, 'clawm')
    return arm

def anim_beast(arm):
    g = lambda *a: a
    act2(arm, 'idle', 48, [('spine', 'X', lambda t: 0.015 * sin(T * t)), ('head', 'X', lambda t: 0.04 * sin(T * t + 1)), ('tail', 'Z', lambda t: 0.25 * sin(T * t)), ('tail2', 'Z', lambda t: 0.3 * sin(T * t - 0.8)),
        ('jaw', 'X', lambda t: 0.04 * (1 + sin(T * t)))])
    A = 0.55
    legs = [('fup_L', 0), ('hup_R', 0), ('fup_R', 0.5), ('hup_L', 0.5)]
    keys = []
    for b, ph in legs:
        keys.append((b, 'X', (lambda ph: lambda t: -A * sin(T * (t + ph)))(ph)))
        lo = b.replace('up', 'lo')
        keys.append((lo, 'X', (lambda ph: lambda t: 0.9 * max(0, -sin(T * (t + ph) + 1.2)) - 0.1)(ph)))
    keys += [('hips', 'loc', lambda t: (0, 0, 0.03 * abs(sin(T * t * 2)) - 0.01)), ('spine', 'X', lambda t: 0.05 * sin(T * t * 2)), ('head', 'X', lambda t: -0.06 * sin(T * t * 2 + 1)),
             ('tail', 'Z', lambda t: 0.4 * sin(T * t)), ('tail2', 'Z', lambda t: 0.4 * sin(T * t - 0.8))]
    act2(arm, 'walk', 20, keys)
    def lunge(t):
        if t < 0.3: return t / 0.3
        if t < 0.5: return 1 - 3 * (t - 0.3) / 0.2 * 0.7
        return 0.3 * (1 - (t - 0.5) / 0.5)
    act2(arm, 'attack', 20, [('hips', 'loc', lambda t: (0, -0.45 * lunge(t) + 0.0, 0.05 * lunge(t))), ('spine', 'X', lambda t: -0.25 * (1 if t < 0.3 else 0) * t / 0.3 + (0.35 * ((t - 0.3) / 0.2) if 0.3 <= t < 0.5 else 0)),
        ('head', 'X', lambda t: 0.5 * sin(pi * t)), ('jaw', 'X', lambda t: -0.7 * sin(pi * min(1, t * 1.5)) ** 2), ('fup_L', 'X', lambda t: 0.9 * sin(pi * t)), ('fup_R', 'X', lambda t: -0.9 * sin(pi * t)),
        ('tail', 'Z', lambda t: 0.5 * sin(T * t))])
    act2(arm, 'cast', 20, [('head', 'X', lambda t: -0.6 * sin(pi * t)), ('jaw', 'X', lambda t: -0.7 * sin(pi * t)), ('spine', 'X', lambda t: -0.2 * sin(pi * t))])
    act2(arm, 'death', 30, [('hips', 'Y', lambda t: min(1, t * 1.5) * 1.5), ('hips', 'loc', lambda t: (0, 0, -0.55 * min(1, t * 1.5) ** 1.5)), ('head', 'X', lambda t: 0.3 * min(1, t * 2)),
        ('fup_L', 'X', lambda t: -0.8 * min(1, t * 2)), ('hup_L', 'X', lambda t: 0.6 * min(1, t * 2)), ('fup_R', 'X', lambda t: -0.5 * min(1, t * 2))])
    arm.animation_data.action = None

# ================= 蜘蛛 =================
def build_spider():
    reset()
    B = {}
    B['body'] = ((0, 0, 0.42), (0, -0.2, 0.42), None)
    B['abd'] = ((0, 0.1, 0.45), (0, 0.6, 0.5), 'body')
    B['head'] = ((0, -0.2, 0.42), (0, -0.4, 0.4), 'body')
    for s, x in (('L', 1), ('R', -1)):
        for k in range(4):
            y = -0.15 + 0.1 * (k - 1) * 1.0 - 0.05
            yy = [-0.22, -0.08, 0.06, 0.2][k]
            sp = [-0.55, -0.2, 0.2, 0.55][k]
            tip = (x * 0.95, yy + sp * 0.35, 0.0)
            kn = (x * 0.55, yy + sp * 0.15, 0.75)
            B['u%d_%s' % (k, s)] = ((x * 0.1, yy, 0.45), kn, 'body')
            B['l%d_%s' % (k, s)] = (kn, tip, 'u%d_%s' % (k, s))
    arm = mk_arm(B)
    ch = M('skin', (0.15, 0.13, 0.1)); hair = M('hair', (0.3, 0.25, 0.15)); eyeg = M('eyeg', (1, 0.1, 0.1)); orb = M('orbg', (0.5, 0.9, 0.2)); bone = M('bone', (0.8, 0.8, 0.7))
    P = lambda o, b, n: C.part(o, b, arm, n)
    P(ball((0, 0.38, 0.52), 0.3, ch, (1.0, 1.3, 0.95), 3), 'abd', 'abd')
    P(ball((0, 0.5, 0.63), 0.1, orb, (0.8, 1.2, 0.5), 2), 'abd', 'mark')
    P(ball((0, -0.06, 0.45), 0.2, ch, (1, 1.2, 0.85), 3), 'body', 'thorax')
    P(ball((0, -0.3, 0.42), 0.15, ch, (1, 1, 0.9), 3), 'head', 'headb')
    for x in (-1, 1):
        P(capsule((0.05 * x, -0.42, 0.34), (0.06 * x, -0.46, 0.22), 0.025, 0.0, bone, 6), 'head', 'fang')
        for j in range(3):
            P(ball((0.04 * x + 0.03 * x * (j % 2), -0.42, 0.5 + 0.03 * j), 0.022, eyeg, (1, 1, 1), 1), 'head', 'eye')
    for s, x in (('L', 1), ('R', -1)):
        for k in range(4):
            yy = [-0.22, -0.08, 0.06, 0.2][k]; sp = [-0.55, -0.2, 0.2, 0.55][k]
            kn = (x * 0.55, yy + sp * 0.15, 0.75); tip = (x * 0.95, yy + sp * 0.35, 0.0)
            P(capsule((x * 0.1, yy, 0.45), kn, 0.035, 0.028, ch, 8), 'u%d_%s' % (k, s), 'legu')
            P(ball(kn, 0.04, ch), 'u%d_%s' % (k, s), 'knee')
            P(capsule(kn, tip, 0.026, 0.008, ch, 8), 'l%d_%s' % (k, s), 'legl')
    return arm

def anim_spider(arm):
    ks = [('abd', 'X', lambda t: 0.04 * sin(T * t))]
    for s, x in (('L', 1), ('R', -1)):
        for k in range(4):
            ks.append(('u%d_%s' % (k, s), 'Z', lambda t: 0.01 * sin(T * t)))
    act2(arm, 'idle', 48, [('abd', 'X', lambda t: 0.05 * sin(T * t)), ('body', 'loc', lambda t: (0, 0, 0.01 * sin(T * t)))] +
         [('u%d_%s' % (k, s), 'Y', (lambda x, k: lambda t: x * 0.05 * sin(T * t + k))(x, k)) for s, x in (('L', 1), ('R', -1)) for k in range(4)])
    wk = [('body', 'loc', lambda t: (0, 0, 0.02 * sin(T * t * 2))), ('abd', 'X', lambda t: 0.05 * sin(T * t * 2))]
    for s, x in (('L', 1), ('R', -1)):
        for k in range(4):
            ph = ((k % 2) + (0.5 if s == 'R' else 0)) * 0.5
            wk.append(('u%d_%s' % (k, s), 'Z', (lambda x, ph: lambda t: -x * 0.4 * sin(T * (t + ph)))(x, ph)))
            wk.append(('u%d_%s' % (k, s), 'Y', (lambda x, ph: lambda t: x * 0.35 * max(0, sin(T * (t + ph) + 0.5)))(x, ph)))
    act2(arm, 'walk', 16, wk)
    def rear(t): return sin(pi * min(1, t * 1.6)) ** 1.0
    at = [('body', 'X', lambda t: -0.55 * rear(t)), ('body', 'loc', lambda t: (0, -0.25 * max(0, sin(pi * (t - 0.2) / 0.5)) if 0.2 < t < 0.7 else 0, 0.1 * rear(t))), ('head', 'X', lambda t: 0.4 * sin(pi * t)), ('abd', 'X', lambda t: 0.3 * sin(pi * t))]
    for k in (0, 1):
        for s, x in (('L', 1), ('R', -1)):
            at.append(('u%d_%s' % (k, s), 'Y', (lambda x: lambda t: x * 0.7 * rear(t))(x)))
    act2(arm, 'attack', 18, at)
    act2(arm, 'cast', 18, at)
    dd = [('body', 'loc', lambda t: (0, 0, -0.18 * min(1, t * 2))), ('body', 'Y', lambda t: 3.0 * min(1, t * 1.6))]
    for s, x in (('L', 1), ('R', -1)):
        for k in range(4):
            dd.append(('u%d_%s' % (k, s), 'Y', (lambda x: lambda t: -x * 0.9 * min(1, t * 2))(x)))
    act2(arm, 'death', 30, dd)
    arm.animation_data.action = None

# ================= 蝙蝠 =================
def build_bat():
    reset()
    B = {}
    B['body'] = ((0, 0.1, 0.9), (0, -0.1, 0.92), None)
    B['head'] = ((0, -0.1, 0.92), (0, -0.28, 0.95), 'body')
    for s, x in (('L', 1), ('R', -1)):
        B['w1_' + s] = ((x * 0.1, 0, 0.95), (x * 0.55, 0.0, 0.98), 'body')
        B['w2_' + s] = ((x * 0.55, 0, 0.98), (x * 1.1, 0.1, 0.95), 'w1_' + s)
        B['leg_' + s] = ((x * 0.06, 0.18, 0.85), (x * 0.06, 0.3, 0.7), 'body')
    arm = mk_arm(B)
    fur = M('hair', (0.18, 0.12, 0.15)); mem = M('leather', (0.25, 0.1, 0.15)); eyeg = M('eyeg', (1, 0.2, 0.2)); bone = M('bone', (0.85, 0.85, 0.8))
    P = lambda o, b, n: C.part(o, b, arm, n)
    P(ball((0, 0.05, 0.9), 0.17, fur, (0.9, 1.4, 0.9), 3), 'body', 'torso')
    P(ball((0, -0.2, 0.95), 0.12, fur, (1, 1.05, 0.95), 3), 'head', 'headb')
    P(smooth_box((0, -0.31, 0.92), (0.07, 0.07, 0.05), fur, 0.015), 'head', 'snout')
    for x in (-1, 1):
        P(capsule((0.06 * x, -0.2, 1.0), (0.1 * x, -0.17, 1.2), 0.05, 0.0, fur, 8), 'head', 'ear')
        P(ball((0.05 * x, -0.29, 0.97), 0.02, eyeg, (1, 1, 1), 1), 'head', 'eye')
        P(capsule((0.025 * x, -0.34, 0.9), (0.025 * x, -0.34, 0.85), 0.01, 0.0, bone, 5), 'head', 'fang')
    for s, x in (('L', 1), ('R', -1)):
        # 翼膜：薄い板（三角に近い形）
        P(smooth_box((x * 0.33, 0.12, 0.965), (0.46, 0.36, 0.01), mem, 0.004, 0, (0, 0, 0)), 'w1_' + s, 'memb1')
        P(smooth_box((x * 0.82, 0.2, 0.965), (0.5, 0.3, 0.01), mem, 0.004, 0, (0, 0, 0)), 'w2_' + s, 'memb2')
        P(capsule((x * 0.1, 0, 0.95), (x * 0.55, 0, 0.98), 0.02, 0.016, fur, 6), 'w1_' + s, 'armb')
        P(capsule((x * 0.55, 0, 0.98), (x * 1.12, 0.12, 0.95), 0.016, 0.006, fur, 6), 'w2_' + s, 'fingb')
        P(capsule((x * 0.6, 0, 0.98), (x * 0.95, 0.42, 0.95), 0.008, 0.004, fur, 5), 'w2_' + s, 'finga')
        P(capsule((x * 0.06, 0.18, 0.86), (x * 0.06, 0.3, 0.72), 0.02, 0.01, fur, 6), 'leg_' + s, 'legb')
    return arm

def anim_bat(arm):
    def fl(f, ph=0.0, a=0.8):
        return lambda x, t: x * a * sin(T * (t * f) + ph)
    def flap(f, a):
        k = []
        for s, x in (('L', 1), ('R', -1)):
            k.append(('w1_' + s, 'Y', (lambda x: lambda t: -x * a * sin(T * t * f))(x)))
            k.append(('w2_' + s, 'Y', (lambda x: lambda t: -x * a * 0.8 * sin(T * t * f - 0.8))(x)))
        k.append(('body', 'loc', lambda t: (0, 0, 0.06 * a * sin(T * t * f + 1.4))))
        return k
    act2(arm, 'idle', 24, flap(1, 0.55) + [('head', 'X', lambda t: 0.08 * sin(T * t))])
    act2(arm, 'walk', 12, flap(1, 0.8) + [('body', 'X', lambda t: -0.15)])
    act2(arm, 'attack', 14, flap(2, 0.8) + [('body', 'loc', lambda t: (0, -0.5 * sin(pi * t), -0.2 * sin(pi * t))), ('body', 'X', lambda t: 0.6 * sin(pi * t)), ('head', 'X', lambda t: 0.3 * sin(pi * t))])
    act2(arm, 'cast', 14, flap(2, 0.8))
    dd = [('body', 'loc', lambda t: (0, 0, -0.85 * min(1, t * 1.4) ** 2)), ('body', 'X', lambda t: -2.4 * min(1, t * 1.6))]
    for s, x in (('L', 1), ('R', -1)):
        dd.append(('w1_' + s, 'Y', (lambda x: lambda t: x * 0.9 * min(1, t * 2))(x)))
        dd.append(('w2_' + s, 'Y', (lambda x: lambda t: x * 1.1 * min(1, t * 2))(x)))
    act2(arm, 'death', 24, dd)
    arm.animation_data.action = None

# ================= 幽霊 =================
def build_ghost():
    reset()
    B = {}
    B['g0'] = ((0, 0, 0.9), (0, 0, 1.2), None)
    B['g1'] = ((0, 0, 0.9), (0, 0, 0.55), 'g0')
    B['g2'] = ((0, 0, 0.55), (0, 0, 0.25), 'g1')
    B['g3'] = ((0, 0, 0.25), (0, 0, 0.0), 'g2')
    B['head'] = ((0, 0, 1.2), (0, 0, 1.55), 'g0')
    for s, x in (('L', 1), ('R', -1)):
        B['arm_' + s] = ((x * 0.28, 0, 1.1), (x * 0.4, -0.2, 0.8), 'g0')
        B['hand_' + s] = ((x * 0.4, -0.2, 0.8), (x * 0.45, -0.4, 0.55), 'arm_' + s)
    arm = mk_arm(B)
    ec = M('ecto', (0.65, 0.85, 1.0)); dk = M('leather', (0.02, 0.02, 0.04)); eyeg = M('eyeg', (0.8, 1, 1)); bone = M('bone', (0.85, 0.85, 0.8))
    P = lambda o, b, n: C.part(o, b, arm, n)
    P(ball((0, 0.0, 1.1), 0.27, ec, (1, 0.85, 1.1), 3), 'g0', 'chest')
    P(ball((0, 0.0, 0.7), 0.3, ec, (1, 0.9, 1.3), 3), 'g1', 'mid')
    P(ball((0, 0.0, 0.38), 0.3, ec, (1.05, 1.0, 1.15), 3), 'g2', 'low')
    P(ball((0, 0.0, 0.12), 0.27, ec, (1.2, 1.1, 0.9), 3), 'g3', 'tail')
    for k in range(6):
        a = k / 6 * 2 * pi
        P(capsule((0.18 * math.cos(a), 0.18 * math.sin(a), 0.25), (0.28 * math.cos(a), 0.28 * math.sin(a), -0.1), 0.07, 0.0, ec, 8), 'g3', 'rag')
    P(ball((0, 0, 1.42), 0.17, ec, (0.95, 0.95, 1.2), 3), 'head', 'headb')
    for x in (-1, 1):
        P(ball((0.065 * x, -0.14, 1.45), 0.045, dk, (1, 0.6, 1.3), 2), 'head', 'socket')
        P(ball((0.065 * x, -0.17, 1.45), 0.018, eyeg, (1, 1, 1), 1), 'head', 'eye')
    P(ball((0, -0.15, 1.33), 0.05, dk, (1, 0.7, 1.7), 2), 'head', 'mouth')
    for s, x in (('L', 1), ('R', -1)):
        P(capsule((x * 0.28, 0, 1.1), (x * 0.4, -0.2, 0.8), 0.07, 0.05, ec, 10), 'arm_' + s, 'armb')
        P(capsule((x * 0.4, -0.2, 0.8), (x * 0.45, -0.4, 0.55), 0.05, 0.015, ec, 10), 'hand_' + s, 'handb')
        for j in (-1, 0, 1):
            P(capsule((x * 0.45 + 0.02 * j, -0.4, 0.57), (x * 0.47 + 0.05 * j, -0.5, 0.42), 0.012, 0.0, bone, 5), 'hand_' + s, 'claw')
    return arm

def anim_ghost(arm):
    def sway(f, a, ph=0.0):
        return [('g1', 'Y', lambda t: a * sin(T * t * f + ph)), ('g2', 'Y', lambda t: a * 1.3 * sin(T * t * f + ph - 0.9)), ('g3', 'Y', lambda t: a * 1.6 * sin(T * t * f + ph - 1.8)),
                ('g1', 'X', lambda t: a * 0.5 * sin(T * t * f + ph + 1.5)), ('g2', 'X', lambda t: a * 0.7 * sin(T * t * f + ph + 0.6)), ('g3', 'X', lambda t: a * 0.9 * sin(T * t * f + ph - 0.3))]
    arms = lambda a: [('arm_L', 'X', lambda t: a * sin(T * t)), ('arm_R', 'X', lambda t: a * sin(T * t + 1.5)), ('hand_L', 'X', lambda t: -0.3 * a * sin(T * t)), ('hand_R', 'X', lambda t: -0.3 * a * sin(T * t + 1.5))]
    bob = lambda a: ('g0', 'loc', lambda t: (0, 0, a * sin(T * t)))
    act2(arm, 'idle', 48, sway(1, 0.12) + arms(0.15) + [bob(0.05), ('head', 'X', lambda t: 0.06 * sin(T * t + 1))])
    act2(arm, 'walk', 24, sway(1, 0.25) + arms(0.3) + [bob(0.06), ('g0', 'X', lambda t: -0.15)])
    act2(arm, 'attack', 18, sway(2, 0.15) + [('g0', 'loc', lambda t: (0, -0.5 * sin(pi * t), 0)), ('g0', 'X', lambda t: -0.4 * sin(pi * t)), ('arm_L', 'X', lambda t: 1.6 * sin(pi * t)), ('arm_R', 'X', lambda t: 1.6 * sin(pi * t)), ('head', 'X', lambda t: -0.4 * sin(pi * t))])
    act2(arm, 'cast', 24, sway(2, 0.15) + [('arm_L', 'X', lambda t: -2.4 * sin(pi * t)), ('arm_R', 'X', lambda t: -2.4 * sin(pi * t)), ('head', 'X', lambda t: -0.3 * sin(pi * t))])
    act2(arm, 'death', 30, [('g0', 'loc', lambda t: (0, 0, -0.9 * min(1, t * 1.3) ** 1.5)), ('g0', 'X', lambda t: 0.5 * min(1, t * 2)), ('arm_L', 'X', lambda t: -1.5 * min(1, t * 2)), ('arm_R', 'X', lambda t: -1.5 * min(1, t * 2))])
    arm.animation_data.action = None


# ================= 蠍 =================
def build_scorpion():
    reset()
    B = {}
    B['body'] = ((0, 0.1, 0.3), (0, -0.2, 0.3), None)
    B['t1'] = ((0, 0.25, 0.35), (0, 0.55, 0.6), 'body')
    B['t2'] = ((0, 0.55, 0.6), (0, 0.5, 0.95), 't1')
    B['t3'] = ((0, 0.5, 0.95), (0, 0.2, 1.1), 't2')
    for s, x in (('L', 1), ('R', -1)):
        B['pa_' + s] = ((x * 0.18, -0.25, 0.3), (x * 0.5, -0.55, 0.3), 'body')
        B['pb_' + s] = ((x * 0.5, -0.55, 0.3), (x * 0.45, -0.85, 0.3), 'pa_' + s)
        for k in range(4):
            yy = [-0.1, 0.0, 0.1, 0.2][k]
            B['u%d_%s' % (k, s)] = ((x * 0.15, yy, 0.3), (x * 0.5, yy, 0.45), 'body')
            B['l%d_%s' % (k, s)] = ((x * 0.5, yy, 0.45), (x * 0.7, yy, 0.0), 'u%d_%s' % (k, s))
    arm = mk_arm(B)
    ch = M('skin', (0.5, 0.35, 0.15)); dk = M('hair', (0.3, 0.2, 0.08)); eyeg = M('eyeg', (1, 0.2, 0.1)); orb = M('orbg', (0.6, 0.9, 0.2)); bone = M('bone', (0.2, 0.15, 0.1))
    P = lambda o, b, n: C.part(o, b, arm, n)
    P(ball((0, 0.1, 0.32), 0.26, ch, (1.0, 1.4, 0.55), 3), 'body', 'carap')
    P(ball((0, -0.2, 0.34), 0.17, dk, (1.0, 1.0, 0.7), 2), 'body', 'head')
    for x in (-1, 1): P(ball((0.06 * x, -0.3, 0.42), 0.022, eyeg, (1, 1, 1), 1), 'body', 'eye')
    P(ball((0, 0.4, 0.46), 0.12, ch, (1, 1.2, 1), 2), 't1', 't1b')
    P(capsule((0, 0.55, 0.6), (0, 0.5, 0.95), 0.1, 0.08, ch), 't2', 't2b')
    P(ball((0, 0.4, 1.06), 0.1, ch, (1, 1.3, 1), 2), 't3', 't3b')
    P(capsule((0, 0.28, 1.1), (0, 0.12, 0.98), 0.04, 0.0, orb, 8), 't3', 'sting')
    for s, x in (('L', 1), ('R', -1)):
        P(capsule((x * 0.18, -0.25, 0.3), (x * 0.5, -0.55, 0.3), 0.05, 0.045, dk, 8), 'pa_' + s, 'pa')
        P(ball((x * 0.48, -0.78, 0.3), 0.11, ch, (0.7, 1.4, 0.4), 2), 'pb_' + s, 'claw')
        P(capsule((x * 0.5, -0.55, 0.3), (x * 0.45, -0.85, 0.3), 0.05, 0.04, ch, 8), 'pb_' + s, 'pb')
        for k in range(4):
            yy = [-0.1, 0.0, 0.1, 0.2][k]
            P(capsule((x * 0.15, yy, 0.3), (x * 0.5, yy, 0.45), 0.025, 0.02, dk, 6), 'u%d_%s' % (k, s), 'lu')
            P(capsule((x * 0.5, yy, 0.45), (x * 0.7, yy, 0.0), 0.02, 0.008, dk, 6), 'l%d_%s' % (k, s), 'll')
    return arm

def anim_scorpion(arm):
    legs = []
    for s, x in (('L', 1), ('R', -1)):
        for k in range(4):
            ph = ((k % 2) + (0.5 if s == 'R' else 0)) * 0.5
            legs.append(('u%d_%s' % (k, s), 'Y', (lambda x, ph: lambda t: x * 0.3 * max(0, sin(T * (t + ph))))(x, ph)))
            legs.append(('u%d_%s' % (k, s), 'Z', (lambda x, ph: lambda t: -x * 0.3 * sin(T * (t + ph)))(x, ph)))
    tail = lambda a: [('t1', 'X', lambda t: a * sin(T * t)), ('t2', 'X', lambda t: a * 0.8 * sin(T * t - 0.7)), ('t3', 'X', lambda t: a * 0.6 * sin(T * t - 1.4))]
    act2(arm, 'idle', 48, tail(0.12) + [('pa_L', 'Z', lambda t: 0.1 * sin(T * t)), ('pa_R', 'Z', lambda t: -0.1 * sin(T * t))])
    act2(arm, 'walk', 16, legs + tail(0.15) + [('body', 'loc', lambda t: (0, 0, 0.015 * sin(T * t * 2)))])
    act2(arm, 'attack', 16, [('t1', 'X', lambda t: -1.0 * sin(pi * t) ** 0.7), ('t2', 'X', lambda t: -0.6 * sin(pi * t)), ('t3', 'X', lambda t: 0.9 * sin(pi * t)), ('body', 'loc', lambda t: (0, -0.2 * sin(pi * t), 0)),
        ('pa_L', 'Z', lambda t: 0.6 * sin(pi * t)), ('pa_R', 'Z', lambda t: -0.6 * sin(pi * t))])
    act2(arm, 'cast', 16, [('t1', 'X', lambda t: -0.8 * sin(pi * t))])
    dd = [('body', 'loc', lambda t: (0, 0, -0.1 * min(1, t * 2))), ('body', 'Y', lambda t: 3.1 * min(1, t * 1.6))]
    for s, x in (('L', 1), ('R', -1)):
        for k in range(4): dd.append(('u%d_%s' % (k, s), 'Y', (lambda x: lambda t: -x * 0.8 * min(1, t * 2))(x)))
    act2(arm, 'death', 30, dd)
    arm.animation_data.action = None

# ================= 人食い植物 =================
def build_plant():
    reset()
    B = {}
    B['root'] = ((0, 0, 0.0), (0, 0, 0.25), None)
    B['s1'] = ((0, 0, 0.25), (0, 0, 0.65), 'root')
    B['s2'] = ((0, 0, 0.65), (0, -0.1, 1.05), 's1')
    B['head'] = ((0, -0.1, 1.05), (0, -0.25, 1.25), 's2')
    B['jaw'] = ((0, -0.1, 1.05), (0, -0.3, 0.95), 's2')
    for k, a in enumerate((0, 2.1, 4.2)):
        B['vine%d' % k] = ((0.1 * math.cos(a), 0.1 * math.sin(a), 0.1), (0.5 * math.cos(a), 0.5 * math.sin(a), 0.2), 'root')
        B['vine%db' % k] = ((0.5 * math.cos(a), 0.5 * math.sin(a), 0.2), (0.85 * math.cos(a), 0.85 * math.sin(a), 0.05), 'vine%d' % k)
    arm = mk_arm(B)
    gr = M('skin', (0.18, 0.42, 0.14)); fl = M('cloak', (0.65, 0.12, 0.3)); eyeg = M('eyeg', (1, 0.9, 0.2)); bone = M('bone', (0.9, 0.9, 0.8)); dk = M('hair', (0.1, 0.25, 0.08))
    P = lambda o, b, n: C.part(o, b, arm, n)
    P(ball((0, 0, 0.12), 0.28, dk, (1.2, 1.2, 0.5), 2), 'root', 'bulb')
    P(capsule((0, 0, 0.2), (0, 0, 0.65), 0.1, 0.085, gr, 10), 's1', 'st1')
    P(capsule((0, 0, 0.65), (0, -0.1, 1.05), 0.085, 0.07, gr, 10), 's2', 'st2')
    P(ball((0, -0.12, 1.15), 0.24, fl, (1.1, 1.0, 0.8), 3), 'head', 'flower')
    for k in range(8):
        a = k / 8 * 2 * pi
        P(capsule((0.2 * math.cos(a), -0.12 + 0.2 * math.sin(a), 1.15), (0.42 * math.cos(a), -0.12 + 0.42 * math.sin(a), 1.35), 0.07, 0.0, fl, 6), 'head', 'petal')
    P(ball((0, -0.25, 1.15), 0.12, dk, (1, 0.6, 1), 2), 'head', 'maw')
    P(ball((0, -0.2, 1.0), 0.14, fl, (1.1, 0.9, 0.5), 2), 'jaw', 'jawb')
    for j in (-1, 0, 1): P(capsule((0.06 * j, -0.3, 1.05), (0.06 * j, -0.32, 0.95), 0.014, 0.0, bone, 5), 'head', 'fang')
    for x in (-1, 1): P(ball((0.1 * x, -0.2, 1.3), 0.025, eyeg, (1, 1, 1), 1), 'head', 'eye')
    for k, a in enumerate((0, 2.1, 4.2)):
        P(capsule((0.1 * math.cos(a), 0.1 * math.sin(a), 0.1), (0.5 * math.cos(a), 0.5 * math.sin(a), 0.2), 0.04, 0.03, gr, 6), 'vine%d' % k, 'v')
        P(capsule((0.5 * math.cos(a), 0.5 * math.sin(a), 0.2), (0.85 * math.cos(a), 0.85 * math.sin(a), 0.05), 0.03, 0.01, gr, 6), 'vine%db' % k, 'vb')
    return arm

def anim_plant(arm):
    sw = lambda a: [('s1', 'X', lambda t: a * sin(T * t)), ('s2', 'X', lambda t: a * 1.3 * sin(T * t - 0.8)), ('head', 'X', lambda t: a * sin(T * t - 1.5)),
        ('vine0', 'Y', lambda t: 0.2 * sin(T * t)), ('vine1', 'Y', lambda t: 0.2 * sin(T * t + 2)), ('vine2', 'Y', lambda t: 0.2 * sin(T * t + 4))]
    act2(arm, 'idle', 48, sw(0.08) + [('jaw', 'X', lambda t: 0.1 * (1 + sin(T * t)))])
    act2(arm, 'walk', 24, sw(0.2) + [('jaw', 'X', lambda t: 0.15 * (1 + sin(T * t * 2))), ('root', 'loc', lambda t: (0, 0, 0.04 * abs(sin(T * t))))])
    act2(arm, 'attack', 16, [('s1', 'X', lambda t: -0.5 * sin(pi * t)), ('s2', 'X', lambda t: -0.8 * sin(pi * t)), ('jaw', 'X', lambda t: -0.9 * sin(pi * min(1, t * 1.5)) ** 2), ('head', 'X', lambda t: -0.3 * sin(pi * t))])
    act2(arm, 'cast', 16, [('s2', 'X', lambda t: 0.4 * sin(pi * t)), ('jaw', 'X', lambda t: -0.7 * sin(pi * t))])
    act2(arm, 'death', 30, [('s1', 'X', lambda t: 1.0 * min(1, t * 1.5)), ('s2', 'X', lambda t: 1.2 * min(1, t * 1.5)), ('root', 'loc', lambda t: (0, 0, -0.3 * min(1, t * 1.4)))])
    arm.animation_data.action = None

# ================= スライム =================
def build_blob():
    reset()
    B = {}
    B['b0'] = ((0, 0, 0.0), (0, 0, 0.3), None)
    B['b1'] = ((0, 0, 0.3), (0, 0, 0.7), 'b0')
    arm = mk_arm(B)
    sl = M('ecto', (0.55, 0.62, 0.2)); core = M('orbg', (0.9, 0.9, 0.4)); eyeg = M('eyeg', (1, 1, 0.8)); dk = M('leather', (0.05, 0.05, 0.03))
    P = lambda o, b, n: C.part(o, b, arm, n)
    P(ball((0, 0, 0.25), 0.42, sl, (1.0, 1.0, 0.72), 3), 'b0', 'base')
    P(ball((0, 0, 0.52), 0.28, sl, (1.0, 1.0, 0.9), 3), 'b1', 'top')
    P(ball((0, 0, 0.3), 0.1, core, (1, 1, 1), 2), 'b0', 'core')
    for x in (-1, 1):
        P(ball((0.12 * x, -0.28, 0.5), 0.07, eyeg, (1, 0.6, 1), 2), 'b1', 'eye')
        P(ball((0.12 * x, -0.34, 0.5), 0.03, dk, (1, 1, 1), 1), 'b1', 'pupil')
    return arm

def anim_blob(arm):
    sq = lambda a, f=1: [('b0', 'loc', lambda t: (0, 0, 0.03 * a * sin(T * t * f))), ('b1', 'X', lambda t: 0.12 * a * sin(T * t * f)), ('b1', 'Y', lambda t: 0.1 * a * sin(T * t * f + 1))]
    act2(arm, 'idle', 48, sq(1))
    act2(arm, 'walk', 20, sq(2, 1) + [('b0', 'loc', lambda t: (0, 0, 0.12 * abs(sin(T * t * 0.5))))])
    act2(arm, 'attack', 16, [('b0', 'loc', lambda t: (0, -0.35 * sin(pi * t), 0.1 * sin(pi * t))), ('b1', 'X', lambda t: 0.6 * sin(pi * t))])
    act2(arm, 'cast', 16, sq(3))
    act2(arm, 'death', 24, [('b0', 'loc', lambda t: (0, 0, -0.15 * min(1, t * 2))), ('b1', 'loc', lambda t: (0, 0, -0.3 * min(1, t * 2)))])
    arm.animation_data.action = None

if __name__ == '__main__':
    import os
    only = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else ['beast', 'spider', 'bat', 'ghost', 'scorpion', 'plant', 'blob']
    o = '/home/claude/hex86h/godot/assets/m3d/'
    for n in only:
        arm = globals()['build_' + n](); globals()['anim_' + n](arm)
        export_glb(o + n + '.glb', anim=True); print('OK', n, os.path.getsize(o + n + '.glb'))
