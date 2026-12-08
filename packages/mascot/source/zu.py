import bpy, bmesh, math, random, sys, os, numpy as np
HERE=os.path.dirname(os.path.abspath(__file__))
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

def lin(h):
    h=h.lstrip('#'); c=[int(h[i:i+2],16)/255 for i in (0,2,4)]
    return [x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4 for x in c]
DEEP='#0D2420'; LIME='#D6F086'

def mat(name,col,rough=0.5,metal=0.0,sheen=0.0,sheen_col=None,coat=0.0,spec=0.5,emit=0.0):
    m=bpy.data.materials.get(name)
    if m: return m
    m=bpy.data.materials.new(name); m.use_nodes=True
    b=m.node_tree.nodes['Principled BSDF']; I=b.inputs
    I['Base Color'].default_value=(*col,1); I['Roughness'].default_value=rough
    I['Metallic'].default_value=metal; I['Sheen Weight'].default_value=sheen
    if sheen_col: I['Sheen Tint'].default_value=(*sheen_col,1)
    I['Coat Weight'].default_value=coat; I['Specular IOR Level'].default_value=spec
    if emit: I['Emission Color'].default_value=(*col,1); I['Emission Strength'].default_value=emit
    return m

def link(o): bpy.context.scene.collection.objects.link(o); return o
def mesh_obj(name,verts,faces,m,smooth=True):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts],[],faces); me.update()
    if smooth: me.shade_smooth()
    me.materials.append(m); return link(bpy.data.objects.new(name,me))

def superellipsoid(a,b,c,e1,e2,n=96,m=72,taper=0.0):
    sp=lambda v,e: math.copysign(abs(v)**e,v)
    V=[];F=[]
    for j in range(m+1):
        v=-math.pi/2+math.pi*j/m
        for i in range(n):
            u=2*math.pi*i/n
            z=sp(math.sin(v),e1); k=1-taper*z
            V.append(Vector((a*k*sp(math.cos(v),e1)*sp(math.cos(u),e2), b*k*sp(math.cos(v),e1)*sp(math.sin(u),e2), c*z)))
    for j in range(m):
        for i in range(n):
            p=j*n+i; q=j*n+(i+1)%n
            F.append((p,q,q+n,p+n))
    return V,F

def tube(path,radii,seg=40,cap=True,flat_end=False):
    pts=[Vector(p) for p in path]
    # Catmull-Rom resample
    P=[];R=[]
    ext=[pts[0]*2-pts[1]]+pts+[pts[-1]*2-pts[-2]]
    for k in range(len(pts)-1):
        p0,p1,p2,p3=ext[k:k+4]
        for s in range(14):
            t=s/14
            P.append(0.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3))
            R.append(radii[k]*(1-t)+radii[k+1]*t)
    P.append(pts[-1]);R.append(radii[-1])
    T=[(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized() for i in range(len(P))]
    N=T[0].orthogonal().normalized(); frames=[]
    for t in T:
        N=(N-t*N.dot(t)).normalized(); frames.append((N,t.cross(N)))
    rings=[]
    def ring(c,r,i): n,b=frames[i]; return [c+(n*math.cos(a)+b*math.sin(a))*r for a in [2*math.pi*j/seg for j in range(seg)]]
    for j in range(8,0,-1):
        a=j/8*math.pi/2*0.98; rings.append(ring(P[0]-T[0]*R[0]*math.sin(a),R[0]*math.cos(a),0))
    for i in range(len(P)): rings.append(ring(P[i],R[i],i))
    if flat_end:
        e=len(P)-1
        for rr,off in ((0.93,0.045),(0.75,0.065),(0.4,0.072),(0.02,0.074)):
            rings.append(ring(P[e]+T[e]*R[e]*off*3,R[e]*rr,e))
    else:
        for j in range(1,9):
            a=j/8*math.pi/2*0.98; rings.append(ring(P[-1]+T[-1]*R[-1]*math.sin(a),R[-1]*math.cos(a),len(P)-1))
    V=[v for r in rings for v in r]; F=[]
    for k in range(len(rings)-1):
        for j in range(seg):
            p=k*seg+j;q=k*seg+(j+1)%seg
            F.append((p,q,q+seg,p+seg))
    F.append(tuple(range(seg))[::-1]); F.append(tuple((len(rings)-1)*seg+j for j in range(seg)))
    return V,F

def fur(obj,count,length,radius,col_root,col_tip,rng,mask=None,gravity=0.35,jitter=0.45,name='fur'):
    me=obj.data; me.calc_loop_triangles()
    mw=obj.matrix_world
    co=np.array([tuple(mw@v.co) for v in me.vertices])
    tri=np.array([t.vertices for t in me.loop_triangles])
    vn=np.array([tuple((mw.to_3x3()@v.normal).normalized()) for v in me.vertices])
    A,B,C=co[tri[:,0]],co[tri[:,1]],co[tri[:,2]]
    area=np.linalg.norm(np.cross(B-A,C-A),axis=1); p=area/area.sum()
    idx=rng.choice(len(tri),count,p=p)
    r1=np.sqrt(rng.random(count)); r2=rng.random(count)
    w=np.stack([1-r1,r1*(1-r2),r1*r2],1)
    P=(co[tri[idx]]*w[:,:,None]).sum(1); N=(vn[tri[idx]]*w[:,:,None]).sum(1)
    N/=np.linalg.norm(N,axis=1)[:,None]
    ln=length*(0.7+0.6*rng.random(count))
    if mask is not None: ln=ln*mask(P)
    d=N+jitter*(rng.random((count,3))-0.5)*2
    # soft clumping flow
    flow=np.array([tuple(noise.noise_vector(Vector(x*5.5))) for x in P])
    d=d+flow*0.55+np.array([0,0,-gravity])
    d/=np.linalg.norm(d,axis=1)[:,None]
    npt=4
    t=np.linspace(0,1,npt)
    pts=P[:,None,:]+(N[:,None,:]*(1-t[None,:,None])+d[:,None,:]*t[None,:,None])*(ln[:,None,None]*t[None,:,None])
    pts[:,:,2]-=(t**2)[None,:]*ln[:,None]*gravity*0.35
    cu=bpy.data.hair_curves.new(name); cu.add_curves([npt]*count)
    cu.attributes['position'].data.foreach_set('vector',pts.astype(np.float32).ravel())
    rad=np.tile(radius*np.linspace(1,0.18,npt),count).astype(np.float32)
    ra=cu.attributes.get('radius') or cu.attributes.new('radius','FLOAT','POINT')
    ra.data.foreach_set('value',rad)
    mname=name+'_m'
    m=bpy.data.materials.get(mname)
    if not m:
        m=mat(mname,col_root,rough=0.62,spec=0.18)
        nt=m.node_tree; hi=nt.nodes.new('ShaderNodeHairInfo'); mix=nt.nodes.new('ShaderNodeMix'); mix.data_type='RGBA'
        mix.inputs[6].default_value=(*col_root,1); mix.inputs[7].default_value=(*col_tip,1)
        nt.links.new(hi.outputs['Intercept'],mix.inputs[0])
        nt.links.new(mix.outputs[2],nt.nodes['Principled BSDF'].inputs['Base Color'])
    cu.materials.append(m)
    return link(bpy.data.objects.new(name,cu))

def furry(name,V,F,count,length,rng,kind='deep',mask=None):
    if kind=='limb':
        o=mesh_obj(name,V,F,mat('skin_deep',lin('#0B201C'),rough=0.9,spec=0.1))
        bpy.context.view_layer.update()
        fur(o,count,length,0.0040,lin('#10302A'),lin('#3A7061'),rng,mask,name='fa')
    elif kind=='deep':
        skin=mat('skin_deep',lin('#0B201C'),rough=0.9,spec=0.1)
        o=mesh_obj(name,V,F,skin)
        bpy.context.view_layer.update()
        fur(o,count,length,0.0040,lin('#0C231F'),lin('#2B5A4E'),rng,mask,name='fd')
    else:
        skin=mat('skin_lime',lin('#D6F086'),rough=0.9,spec=0.1)
        o=mesh_obj(name,V,F,skin)
        bpy.context.view_layer.update()
        fur(o,count,length,0.0030,lin('#D6F086'),lin('#F1FFC0'),rng,mask,gravity=0.15,jitter=0.35,name='fl')
    return o

# ---------- body ----------
BA,BB,BC,E1,E2=1.00,0.74,1.04,0.66,0.78
BZ=1.36; TAPER=0.07
def front_y(x,z):
    zz=max(-0.999,min(0.999,(z-BZ)/BC))
    k=1-TAPER*zz
    cv=(1-abs(zz)**(2/E1))**(E1/2)   # |cos v|^e1
    xx=min(0.999,abs(x)/(BA*k*cv))
    return -BB*k*cv*(1-xx**(2/E2))**(E2/2)

def eye(x,z,kind,look,m,mirror):
    w,h=0.082,0.128
    ox,oz=look
    def P(px,pz,lift): return Vector((px,front_y(px,pz)-lift,pz))
    cx,cz=x+ox,z+oz
    if kind in ('open','wide'):
        if kind=='wide': w,h=0.098,0.150
        n,rings=48,12; V=[P(cx,cz,0.115)];F=[]
        for j in range(1,rings+1):
            r=j/rings
            for i in range(n):
                a=2*math.pi*i/n
                sx=math.copysign(abs(math.cos(a))**0.9,math.cos(a)); sz=math.copysign(abs(math.sin(a))**0.8,math.sin(a))
                lift=0.065+0.050*math.sqrt(max(0,1-r*r)) if j<rings else -0.02
                V.append(P(cx+w*r*sx,cz+h*r*sz,lift))
        for i in range(n): F.append((0,1+i,1+(i+1)%n))
        for j in range(rings-1):
            for i in range(n):
                p=1+j*n+i;q=1+j*n+(i+1)%n
                F.append((p,p+n,q+n,q))
        mesh_obj('eye',V,F,m)
    else:
        W=0.108
        pts=[]
        for i in range(9):
            t=-1+i/4
            dz={'happy':0.062*(1-t*t)-0.02,'closed':-0.030*(1-t*t)+0.01,'calm':0.006}[kind]
            pts.append(P(cx+W*t,cz+dz,0.092))
        mesh_obj('eye',*tube(pts,[0.026]*9,seg=20),m)

def mouth(kind,m):
    if not kind: return
    z=1.455
    P=lambda x,zz: Vector((x,front_y(x,zz)-0.088,zz))
    if kind in ('smile','grin','flat'):
        w,d={'smile':(0.095,0.040),'grin':(0.135,0.070),'flat':(0.055,0.0)}[kind]
        pts=[P(w*t,z-d*(1-t*t)+d*0.5) for t in [-1+i/4 for i in range(9)]]
        mesh_obj('mouth',*tube(pts,[0.016]*9,seg=16),m)
    elif kind=='o':
        pts=[P(0.038*math.cos(a),z+0.042*math.sin(a)) for a in [i/16*2*math.pi for i in range(17)]]
        mesh_obj('mouth',*tube(pts,[0.015]*17,seg=14),m)

def logo_patch():
    img=bpy.data.images.load(os.path.join(HERE,'zusaid-mark.png'))
    m=bpy.data.materials.new('logo'); m.use_nodes=True; nt=m.node_tree
    b=nt.nodes['Principled BSDF']; tx=nt.nodes.new('ShaderNodeTexImage'); tx.image=img; tx.extension='EXTEND'
    nt.links.new(tx.outputs['Color'],b.inputs['Base Color']); b.inputs['Roughness'].default_value=0.34
    b.inputs['Specular IOR Level'].default_value=0.25
    cx,cz,s=0.43,0.92,0.15
    rim=mat('rim',(0.78,0.80,0.76),rough=0.28,metal=1.0)
    def squircle(scale,lift,uv=True,n=96):
        V=[];U=[]
        yaw=math.atan((front_y(cx+0.05,cz)-front_y(cx-0.05,cz))/0.1)
        c=Vector((cx,front_y(cx,cz)-lift,cz))
        ax=Vector((math.cos(yaw),math.sin(yaw),0)); az=Vector((0,0,1))
        for i in range(n):
            a=2*math.pi*i/n
            u=math.copysign(abs(math.cos(a))**0.42,math.cos(a)); v=math.copysign(abs(math.sin(a))**0.42,math.sin(a))
            V.append(c+ax*u*s*scale+az*v*s*scale); U.append((0.5+u*0.5*0.93,0.5+v*0.5*0.93))
        return V,U
    front,U=squircle(1.0,0.125)
    o=mesh_obj('patch',front,[tuple(range(len(front)))],m,smooth=False)
    uvl=o.data.uv_layers.new()
    for li,l in enumerate(o.data.loops): uvl.data[li].uv=U[l.vertex_index]
    a,_=squircle(1.09,0.119); b2,_=squircle(1.09,0.04); n=len(a)
    F=[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]+[tuple(range(n))]
    mesh_obj('patchrim',a+b2,F,rim,smooth=False)

def rbox(center,size,m,bev=0.04,rot=(0,0,0)):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts: v.co=Vector((v.co.x*size[0],v.co.y*size[1],v.co.z*size[2]))
    me=bpy.data.meshes.new('b'); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o=link(bpy.data.objects.new('box',me)); o.location=center; o.rotation_euler=rot
    md=o.modifiers.new('bev','BEVEL'); md.width=bev; md.segments=6
    for p in me.polygons: p.use_smooth=True
    return o
def stroke(pts,r,m): return mesh_obj('s',*tube(pts,[r]*len(pts),seg=20),m)

# arm paths: shoulder -> elbow -> hand, for right side of image (mirrored for left)
ARMS={
 'rest':[(0.86,0.0,1.40),(1.10,-0.06,1.14),(1.14,-0.12,0.86)],
 'wave':[(0.88,0.0,1.38),(1.24,-0.08,1.52),(1.34,-0.14,1.95)],
 'up':[(0.84,0.0,1.55),(1.20,-0.08,1.85),(1.30,-0.12,2.30)],
 'chin':[(0.88,-0.05,1.22),(0.84,-0.74,0.92),(0.22,-0.90,1.22)],
 'type':[(0.88,-0.05,1.20),(1.04,-0.55,0.80),(0.66,-1.05,0.64)],
 'hold':[(0.88,-0.05,1.22),(0.98,-0.60,0.92),(0.62,-0.92,0.86)],
 'lens':[(0.88,-0.05,1.22),(1.20,-0.50,0.92),(1.18,-0.90,0.96)],
 'frame':[(0.88,-0.05,1.18),(1.02,-0.58,0.80),(0.62,-0.98,0.80)],
 'hips':[(0.88,0.0,1.36),(1.24,-0.10,1.08),(0.94,-0.42,0.86)],
 'show':[(0.88,-0.02,1.28),(1.22,-0.20,1.20),(1.48,-0.34,1.42)],
 'offer':[(0.88,-0.04,1.24),(1.20,-0.40,1.04),(1.18,-0.74,1.12)],
}

def build(pose,seed=7):
    rng=np.random.default_rng(seed)
    P=POSES[pose]
    white=mat('eye',(0.86,0.88,0.82),rough=0.14,coat=0.6)
    lime_s=mat('lime_soft',lin(LIME),rough=0.42,coat=0.15)
    deep_s=mat('deep_soft',lin(DEEP),rough=0.36,coat=0.2)
    metal=mat('metal',(0.55,0.58,0.57),rough=0.3,metal=1.0)
    paper=mat('paper',(0.82,0.83,0.80),rough=0.55)
    tilt=P.get('tilt',0); lift=P.get('lift',0)
    before=set(bpy.context.scene.collection.objects)
    # body (fur shortened around the face so features stay crisp)
    V,F=superellipsoid(BA,BB,BC,E1,E2,128,96,TAPER); V=[v+Vector((0,0,BZ)) for v in V]
    def face_mask(p):
        d=np.sqrt((p[:,0]/0.60)**2+((p[:,2]-1.62)/0.38)**2)
        return np.where(p[:,1]<0, 0.30+0.70*np.clip((d-0.7)/0.55,0,1), 1.0)
    furry('body',V,F,125000,0.078,rng,mask=face_mask)
    # crest: one continuous ribbon of lime, ending in the flat terminal of the mark
    path=[(-0.30,0.0,2.28),(-0.16,0.0,2.62),(0.18,-0.01,2.80),(0.66,-0.02,2.80),(0.98,-0.03,2.66),(1.07,-0.03,2.45)]
    V,F=tube(path,[0.12,0.135,0.14,0.14,0.14,0.14],seg=48,flat_end=True)
    furry('crest',V,F,34000,0.030,rng,'lime')
    # arms
    for side,key in ((-1,P['armL']),(1,P['armR'])):
        pts=[(side*x,y,z) for x,y,z in ARMS[key]]
        V,F=tube(pts,[0.175,0.180,0.215],seg=40)
        furry('arm',V,F,15000,0.062,rng,'limb')
    # legs
    for side in (-1,1):
        V,F=superellipsoid(0.275,0.34,0.21,0.80,0.85,56,40)
        V=[v+Vector((side*0.43,-0.12,0.215)) for v in V]
        furry('foot',V,F,9000,0.050,rng)
    eL,eR=P['eyes']
    eye(-0.30,1.67,eL,P.get('look',(0,0)),white,-1)
    eye(0.30,1.67,eR,P.get('look',(0,0)),white,1)
    mouth(P.get('mouth'),white)
    if P.get('prop') not in ('laptop','box'): logo_patch()  # never show the mark half covered
    pr=P.get('prop')
    if pr=='laptop':
        rbox((0,-1.18,0.50),(1.00,0.60,0.045),metal,0.018)
        rbox((0,-1.50,0.78),(1.00,0.035,0.54),metal,0.015,(math.radians(-10),0,0))
        stroke([(0,-1.535,0.79),(0.001,-1.54,0.79)],0.042,lime_s)
    if pr=='check':
        c=Vector((1.50,-0.62,1.78))
        o=rbox(c,(0.56,0.12,0.56),lime_s,0.055); o.modifiers['bev'].width=0.2; o.scale=(1,1,1)
        stroke([c+Vector((-0.14,-0.085,0.0)),c+Vector((-0.04,-0.09,-0.10)),c+Vector((0.15,-0.085,0.11))],0.036,deep_s)
    if pr=='lens':
        c=Vector((1.42,-1.00,1.42))
        stroke([c+Vector((0.30*math.cos(a),0,0.30*math.sin(a))) for a in [i/32*2*math.pi for i in range(33)]],0.052,lime_s)
        stroke([c+Vector((-0.20,0.02,-0.24)),(1.20,-0.92,1.02)],0.058,metal)
    if pr=='card':
        c=Vector((1.88,-0.30,1.88))
        rbox(c,(0.84,0.07,0.98),paper,0.032,(0,0,math.radians(-12)))
        R=Matrix.Rotation(math.radians(-12),3,'Z')
        L=lambda x,z: c+R@Vector((x,-0.055,z))
        stroke([L(-0.28,0.32),L(0.08,0.32)],0.035,deep_s)
        for x,h in ((-0.24,0.20),(0.0,0.34),(0.24,0.52)):
            stroke([L(x,-0.32),L(x,-0.32+h)],0.058,lime_s if x>0.1 else deep_s)
    if pr=='box':
        # an empty frame: dashed outline with a single plus, "nothing here yet"
        c=Vector((0,-1.14,0.84)); w,h,r=0.52,0.36,0.10
        loop=[]
        for cx,cz,a0 in ((w-r,h-r,0),(-w+r,h-r,90),(-w+r,-h+r,180),(w-r,-h+r,270)):
            loop+=[Vector((cx+r*math.cos(math.radians(a0+k*15)),0,cz+r*math.sin(math.radians(a0+k*15)))) for k in range(7)]
        loop.append(loop[0])
        d=[0]
        for p,q in zip(loop,loop[1:]): d.append(d[-1]+(q-p).length)
        def at(t):
            for i in range(len(loop)-1):
                if d[i+1]>=t: return c+loop[i].lerp(loop[i+1],(t-d[i])/max(1e-6,d[i+1]-d[i]))
            return c+loop[-1]
        n=18; L=d[-1]/n
        for k in range(n): stroke([at(k*L+L*0.62*j/5) for j in range(6)],0.030,lime_s)
        for a_,b_ in (((-0.11,0),(0.11,0)),((0,-0.11),(0,0.11))):
            stroke([c+Vector((a_[0],0,a_[1])),c+Vector((b_[0],0,b_[1]))],0.032,lime_s)
    if pr=='confetti':
        r=random.Random(3)
        for k in range(26):
            a=r.uniform(-1,1)
            x=a*2.0; z=r.uniform(2.35,3.25) if abs(x)<1.45 else r.uniform(1.0,3.0)
            rbox((x,r.uniform(-0.5,0.4),z),(r.uniform(0.07,0.15),0.018,r.uniform(0.035,0.06)),
                 [lime_s,lime_s,deep_s,paper][k%4],0.008,(r.uniform(-1,1),r.uniform(-1.5,1.5),r.uniform(-1,1)))
    # tilt / lift the whole character
    bpy.context.view_layer.update()
    if tilt or lift:
        piv=Vector((0,0,0.2))
        T=Matrix.Translation(Vector((0,0,lift))+piv)@Matrix.Rotation(math.radians(tilt),4,'Y')@Matrix.Translation(-piv)
        for o in set(bpy.context.scene.collection.objects)-before:
            if o.name.startswith('foot') and not lift: continue
            o.matrix_world=T@o.matrix_world

POSES={
 'default':   dict(armL='rest',armR='rest',eyes=('open','open'),mouth='smile'),
 'welcome':   dict(armL='rest',armR='wave',eyes=('open','open'),mouth='grin',tilt=-3),
 'thinking':  dict(armL='chin',armR='rest',eyes=('open','open'),mouth='flat',look=(-0.055,0.065),tilt=-4),
 'working':   dict(armL='type',armR='type',eyes=('open','open'),look=(0,-0.055),prop='laptop'),
 'celebrating':dict(armL='up',armR='up',eyes=('happy','happy'),mouth='grin',lift=0.22,prop='confetti'),
 'success':   dict(armL='hips',armR='offer',eyes=('happy','happy'),mouth='smile',prop='check'),
 'curious':   dict(armL='rest',armR='lens',eyes=('wide','wide'),mouth='o',look=(0.05,0.0),tilt=9,prop='lens'),
 'explaining':dict(armL='rest',armR='show',eyes=('open','open'),mouth='smile',look=(0.035,0),prop='card'),
 'empty':     dict(armL='frame',armR='frame',eyes=('open','open'),mouth='flat',look=(0,-0.05),tilt=0,prop='box'),
 'loading':   dict(armL='rest',armR='rest',eyes=('closed','closed'),mouth='smile'),
}

def scene(res,samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene
    sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=samples
    sc.cycles.use_denoising=True; sc.cycles.max_bounces=6; sc.cycles.use_adaptive_sampling=True
    sc.cycles.adaptive_threshold=0.025
    sc.render.film_transparent=True
    sc.render.resolution_x=sc.render.resolution_y=res
    sc.render.image_settings.file_format='PNG'; sc.render.image_settings.color_mode='RGBA'
    sc.view_settings.view_transform='Standard'
    try: sc.cycles_curves.shape='RIBBONS'
    except Exception: pass
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True
    bg=w.node_tree.nodes['Background']; bg.inputs[0].default_value=(0.85,0.87,0.86,1); bg.inputs[1].default_value=0.42
    def area(loc,power,size,col=(1,1,1)):
        l=bpy.data.lights.new('a','AREA'); l.energy=power; l.size=size; l.color=col
        o=link(bpy.data.objects.new('a',l)); o.location=loc
        o.rotation_euler=(Vector((0,0,1.4))-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    area((-3.6,-4.2,5.2),300,3.2,(1.0,0.96,0.91))
    area((4.5,-3.0,2.0),75,3.5,(0.92,0.96,1.0))
    area((3.2,3.0,4.0),420,1.6,(0.93,1.0,0.90))
    area((-3.6,2.6,2.6),240,1.6,(0.90,0.97,1.0))
    cam=bpy.data.cameras.new('c'); cam.lens=99
    co=link(bpy.data.objects.new('c',cam)); sc.camera=co
    tgt=Vector((0,0,1.58)); co.location=Vector((0,-13.6,2.65))
    co.rotation_euler=(tgt-co.location).to_track_quat('-Z','Y').to_euler()
    # contact shadow catcher
    s=14
    fl=mesh_obj('floor',[(-s,-s,0),(s,-s,0),(s,s,0),(-s,s,0)],[(0,1,2,3)],mat('floor',(0.8,0.8,0.8),rough=1),smooth=False)
    fl.is_shadow_catcher=True
    bpy.data.objects.remove(fl)
    return sc

if __name__=='__main__':
    res,samples=int(sys.argv[1]),int(sys.argv[2])
    for pose in sys.argv[3:]:
        sc=scene(res,samples); build(pose)
        sc.render.filepath=os.path.join(HERE,'render',f'{pose}.png')
        bpy.ops.render.render(write_still=True)
        print('DONE',pose,flush=True)
