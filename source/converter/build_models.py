# Turns the raw Fusion export into a game model.
#   python build_models.py camo        (or redwhite)
# Needs Python with: pip install bpy numpy   (or run it with Blender's own Python)
# Reads ../redwhite.bin/.json and ../camo.bin/.json, written by ../exp.py run inside Fusion.
# Writes ../../models/sabot_<skin>.glb
# New skin made only of new colors: copy the MAP idea below. Changed CAD: run exp.py in Fusion again, then this.
# If a leg or arm joint moved in the CAD, update PV / LG here AND data/rig.json, then run the tests.
import os
import bpy,json,sys,math,random,numpy as np,bmesh
HERE=os.path.dirname(os.path.abspath(__file__));SRC=os.path.dirname(HERE);OUT=os.path.join(os.path.dirname(SRC),'models')
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
skin=sys.argv[1];K=.1  # 1 unit = 10 cm; cm -> units
bpy.ops.wm.read_factory_settings(use_empty=True);sc=bpy.context.scene
R=lambda p:Vector((-p[0]*K,-p[1]*K,p[2]*K))   # face +Y in Blender = -Z in Godot
# --- pivots in cm (CAD frame, bake pose)
sh=np.array([0,-2.425,18.79]);el=sh+10*np.array([0,math.cos(math.radians(20)),math.sin(math.radians(20))]);wr=el+np.array([0,-7,0])
PV={'body':((0,0,0),None),'cannon':((0,3.5,16.45),'body'),'gun':((0,3.5,16.45),'cannon'),'fwR':((-1.335,8.897,16.45),'gun'),'fwL':((1.335,8.897,16.45),'gun'),'piston':((0,10.45,16.45),'gun'),'crank':((0,12.93,16.1),'gun'),'link':((0,12.318,15.82),'gun'),
'arm_mount':((0,-1.75,16.39),'body'),'arm_swivel':((0,-1.75,16.39),'arm_mount'),'arm_shoulder':(sh,'arm_swivel'),'arm_elbow':(el,'arm_shoulder'),'arm_wrist':(wr,'arm_elbow'),
'claw_gear':((-.55,-3.903,22.21),'arm_wrist'),'finger_R':((-.8,-5.434,22.21),'arm_wrist'),'finger_L':((.8,-5.434,22.21),'arm_wrist'),'flink_R':((-1.931,-4.303,22.21),'arm_wrist'),'flink_L':((1.931,-4.303,22.21),'arm_wrist'),'jaw_R':((-1.368,-7.352,22.21),'finger_R'),'jaw_L':((1.368,-7.352,22.21),'finger_L')}
LG=dict(FL=((-5.5,-7.5,8.),(-10.633,-8.59,8.),(-13.675,-11.632,14.144),(-15.152,-17.152,-.17)),FR=((5.5,-7.5,8.),(6.59,-12.633,8.),(9.632,-15.675,14.144),(15.152,-17.152,-.17)),RL=((-5.5,7.5,8.),(-6.59,12.633,8.),(-9.632,15.675,14.144),(-15.152,17.152,-.17)),RR=((5.5,7.5,8.),(10.633,8.59,8.),(13.675,11.632,14.144),(15.152,17.152,-.17)))
for l,(h,f,k,t) in LG.items(): PV[l+'_coxa']=(h,'body');PV[l+'_femur']=(f,l+'_coxa');PV[l+'_tibia']=(k,l+'_femur')
EM={'muzzle':((0,-19.9,16.45),'gun'),'sense_cam':((-.06,1.2,19.3),'gun'),'grip_point':((0,-10.2,22.21),'arm_wrist'),'eye':((0,-9.9,11.9),'body')}
for l,v in LG.items(): EM[l+'_foot']=(v[3],l+'_tibia')
def grp(p,b):
    s=p.split('+');q=s[0].split(':')[0]
    if q=='Cannon':
        if len(s)==1 or 'MG90S_step' in s[1]: return 'cannon'
        for a,g in(('FW_Wheel_R','fwR'),('FW_Wheel_L','fwL'),('FW_Piston','piston')):
            if a in p: return g
        return 'gun'
    if p=='MG90S_step:3':return 'gun'
    if p=='MG90S horn:3':return 'crank'
    if q=='Feed_Link':return 'link'
    if 'Seeed' in p:return 'gun'
    if q.startswith('Leg_'):
        for a,g in(('Tibia','tibia'),('Femur','femur'),('Coxa','coxa')):
            if a in p:return q[4:]+'_'+g
        return 'body'
    if 'Leg_Armor' in p:
        a=s[-1].split(':')[0].split('_');return a[2]+'_'+dict(Hip='coxa',Femur='femur',Shin='tibia')[a[0]]
    if q=='Gripper':
        for a,g in(('Claw_Gear','claw_gear'),('Finger_Geared:1','finger_R'),('Finger_Geared:2','finger_L'),('Finger_Link:1','flink_R'),('Finger_Link:2','flink_L'),('Jaw:1','jaw_R'),('Jaw:2','jaw_L'),('Rod_Small:1','finger_R'),('Rod_Small:3','finger_L'),('Rod_Small:2','flink_R'),('Rod_Small:4','flink_L'),('Gripper_Claw','arm_wrist'),('Gripper_Forearm','arm_elbow'),('Gripper_Upper_Arm','arm_shoulder'),('Gripper_Turntable','arm_swivel')):
            if a in p:return g
        return 'arm_mount'
    if 'Deck_Hook' in p:return 'hook'
    return 'body'
PV['hook']=((0,0,0),'body')
def load(tag):
    s=json.load(open(os.path.join(SRC,tag+'.json')));B=open(os.path.join(SRC,tag+'.bin'),'rb').read();o={}
    for p,i,b,a,off,nv,nt in s['parts']:
        v=np.frombuffer(B,'f4',nv*3,off).reshape(-1,3);n=np.frombuffer(B,'f4',nv*3,off+nv*12).reshape(-1,3);t=np.frombuffer(B,'i4',nt*3,off+nv*24).reshape(-1,3)
        o.setdefault((p,i,b),[]).append((a,v,n,t))
    return s,o
rs,rw=load('redwhite');bodies={};col={}
PURPLE='Opaque(255,0,255)'
def hexc(c):return tuple(c) if c else (160,160,160)
if skin=='camo':
    cs,cm=load('camo');gm=json.load(open(os.path.join(HERE,'groups.json')));col.update(cs['col'])
    fix=dict(body='body',gun='gun',fwR='fwR',fwL='fwL',piston='piston',crank='crank',link='link')
    # static turret pieces: match by bounding box against the red/white model
    ref=[(np.concatenate([x[1] for x in q]),grp(p,b)) for (p,i,b),q in rw.items() if grp(p,b) in('cannon','hook')]
    ref=[(np.r_[v.min(0),v.max(0)],g) for v,g in ref]
    for (p,i,b),q in cm.items():
        g=gm[p.split(':')[0]+'|'+str(i)];g=fix.get(g) or g[:2]+'_'+dict(c='coxa',f='femur',t='tibia')[g[-1]]
        if g=='body':
            v=np.concatenate([x[1] for x in q]);bb=np.r_[v.min(0),v.max(0)]
            m=[h for r,h in ref if abs(r-bb).max()<.02]
            if m:g=m[0]
            elif p.startswith('Cannon'):g='cannon'
        bodies[(p,i,b)]=(g,q)
    MAP={'Paint - Enamel Glossy (White)':'MIL Olive Drab','Opaque(255,255,255)':'MIL Olive Drab','Opaque(251,250,245)':'MIL Olive Drab','Opaque(246,246,243)':'MIL Olive Drab','Sabot Red Paint':'MIL Earth Brown','Paint - Enamel Glossy (Red)':'MIL Earth Brown','Sabot Gunmetal Paint':'MIL Gun Steel','Plastic - Matte (Black)':'MIL Soot Black','Plastic - Matte (Gray)':'MIL Camo Black','Opaque(229,229,229)':'MIL Olive Drab','Opaque(153,156,148)':'MIL Olive Drab','Opaque(177,25,25)':'MIL Servo Case','Opaque(76,76,76)':'MIL Servo Case'}
    for k,q in rw.items():
        if k[0].startswith('Gripper'):
            alt=any(x in k[0] for x in('Arm_2','Base:1','Jaw','Finger_Link'))
            bodies[k]=(grp(k[0],k[2]),[(('MIL Camo Black' if alt and MAP.get(a)=='MIL Olive Drab' else MAP.get(a,a)),v,n,t) for a,v,n,t in q])
    for a,c in rs['col'].items():col.setdefault(a,c)
else:
    col.update(rs['col'])
    for k,q in rw.items():bodies[k]=(grp(k[0],k[2]),q)
# --- drop bodies completely buried inside their own moving part
import collections
G=collections.defaultdict(list)
for k,(g,q) in bodies.items():G[g].append(k)
random.seed(1);rays=[]
for i in range(48):
    z=1-2*(i+.5)/48;a=i*2.39996;r=math.sqrt(1-z*z);rays.append(Vector((r*math.cos(a),r*math.sin(a),z)))
keep={};dropped=0
for g,ks in G.items():
    V=[];T=[];o=0
    for k in ks:
        for a,v,n,t in bodies[k][1]:V.append(v);T.append(t+o);o+=len(v)
    bv=BVHTree.FromPolygons(np.concatenate(V).tolist(),np.concatenate(T).tolist())
    for k in ks:
        v=np.concatenate([x[1] for x in bodies[k][1]]);n=np.concatenate([x[2] for x in bodies[k][1]]);size=(v.max(0)-v.min(0)).max();seen=0
        idx=np.random.RandomState(0).choice(len(v),min(120,len(v)),False)
        for j in idx:
            nn=Vector(n[j].tolist());p=Vector(v[j].tolist())+nn*.004
            for d in rays:
                if d.dot(nn)>.05 and bv.ray_cast(p,d)[0] is None:seen+=1;break
            if seen>=2:break
        if seen<2 or size<.11:dropped+=1
        else:keep[k]=1
print('dropped',dropped,'kept',len(keep))
# --- objects
mats={}
def mat(a):
    c=(58,58,60) if a==PURPLE else hexc(col.get(a));key=a if not a.startswith('Opaque') else 'c%02x%02x%02x'%c
    if key in mats:return mats[key]
    m=bpy.data.materials.new(key);m.use_nodes=True;b=m.node_tree.nodes['Principled BSDF'];l=[((x/255)/12.92 if x/255<=.04045 else ((x/255+.055)/1.055)**2.4) for x in c]
    b.inputs['Base Color'].default_value=(*l,1);steel='Steel' in a or 'Gunmetal' in a;b.inputs['Metallic'].default_value=.75 if steel else 0;b.inputs['Roughness'].default_value=.38 if steel else (.75 if a.startswith('MIL') else .42)
    mats[key]=m;return m
nodes={}
for g,(p,par) in PV.items():
    o=bpy.data.objects.new(g,None);sc.collection.objects.link(o);nodes[g]=o
for g,(p,par) in PV.items():
    if par:nodes[g].parent=nodes[par];nodes[g].location=R(p)-R(PV[par][0])
    else:nodes[g].location=R(p)
nodes['body'].name='Sabot'
for e,(p,par) in EM.items():
    o=bpy.data.objects.new(e,None);sc.collection.objects.link(o);o.parent=nodes[par];o.location=R(p)-R(PV[par][0])
tot=0
for g,ks in G.items():
    parts=[]
    for k in ks:
        if k not in keep:continue
        nt=sum(len(x[3]) for x in bodies[k][1])
        me=bpy.data.meshes.new('t');V=np.concatenate([x[1] for x in bodies[k][1]]);F=[];mi=[];o=0;ml=[]
        for a,v,n,t in bodies[k][1]:
            m=mat(a)
            if m not in ml:ml.append(m)
            F.append(t+o);mi+=[ml.index(m)]*len(t);o+=len(v)
        P=np.stack([-V[:,0]*K,-V[:,1]*K,V[:,2]*K],1)-np.array(R(PV[g][0]))
        me.from_pydata(P.tolist(),[],np.concatenate(F).tolist());me.polygons.foreach_set('material_index',mi)
        for m in ml:me.materials.append(m)
        bm=bmesh.new();bm.from_mesh(me);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=2e-5);bmesh.ops.dissolve_degenerate(bm,edges=bm.edges,dist=1e-6)
        for f in bm.faces:f.smooth=True
        for e in bm.edges:
            e.smooth=not(len(e.link_faces)==2 and e.calc_face_angle(0)>math.radians(28)) and len(e.link_faces)==2
        bm.to_mesh(me);bm.free()
        ob=bpy.data.objects.new('p',me);sc.collection.objects.link(ob)
        mech=len(ml)==1 or not any(m.name.startswith('MIL') for m in ml) or 'mg996' in k[0] or 'MG90S' in k[0]
        ext=(V.max(0)-V.min(0)).max()
        lim=max(160,int(900*min(ext/3,1.5)))
        if mech and nt>lim:
            q=ob.modifiers.new('d','DECIMATE');q.ratio=max(.12,lim/nt);bpy.context.view_layer.objects.active=ob;bpy.ops.object.modifier_apply({'object':ob} if False else 'EXEC_DEFAULT',modifier='d')
        parts.append(ob)
    if not parts:print('EMPTY',g);continue
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    if len(parts)>1:bpy.ops.object.join()
    ob=parts[0];ob.data.validate();ob.name=g+'_mesh';ob.data.name=g+'_mesh';ob.parent=nodes[g];tot+=len(ob.data.polygons)
print(skin,'tris',tot,'materials',len(mats))
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT,f'sabot_{skin}.glb'),export_format='GLB',export_yup=True,export_apply=False)
