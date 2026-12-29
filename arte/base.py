import bpy,math,random
import numpy as np
from mathutils import Vector,noise,Matrix
PPU=48/math.sqrt(.5)          # pixels do jogo por unidade
def limpar():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def cena(w,h,samples,transp=True,sol=4.6,ceu=.55):
    s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.device='CPU'; s.cycles.samples=samples
    s.cycles.use_denoising=True; s.cycles.max_bounces=5; s.cycles.transparent_max_bounces=4
    s.render.resolution_x=w; s.render.resolution_y=h; s.render.film_transparent=transp
    s.view_settings.view_transform='Standard'; s.view_settings.look='None'
    s.render.image_settings.file_format='PNG'; s.render.image_settings.color_mode='RGBA' if transp else 'RGB'
    wd=bpy.data.worlds.new('w'); s.world=wd; wd.use_nodes=True
    b=wd.node_tree.nodes.get('Background') or wd.node_tree.nodes.new('ShaderNodeBackground'); b.inputs[0].default_value=(.62,.78,1,1); b.inputs[1].default_value=ceu
    if not any(n.type=='OUTPUT_WORLD' for n in wd.node_tree.nodes):
        o=wd.node_tree.nodes.new('ShaderNodeOutputWorld'); wd.node_tree.links.new(b.outputs[0],o.inputs[0])
    l=bpy.data.lights.new('sol','SUN'); l.energy=sol; l.angle=.05; l.color=(1,.93,.8)
    o=bpy.data.objects.new('sol',l); s.collection.objects.link(o)
    # luz vem do alto, da esquerda da tela
    d=Vector((.75,.95,-1.25)); o.rotation_euler=d.to_track_quat('-Z','Y').to_euler()
def camera(alvo,largura_un):
    c=bpy.data.cameras.new('c'); c.type='ORTHO'; c.ortho_scale=largura_un; c.clip_end=500
    o=bpy.data.objects.new('c',c); bpy.context.scene.collection.objects.link(o); bpy.context.scene.camera=o
    f=Vector((-math.cos(math.radians(30))/math.sqrt(2),math.cos(math.radians(30))/math.sqrt(2),-.5))
    o.location=Vector(alvo)-f*120; o.rotation_euler=f.to_track_quat('-Z','Y').to_euler(); return o
def mat(nome,cor,rug=.8,metal=0,attr=False,transl=0,bump=0,escala=20):
    m=bpy.data.materials.new(nome); m.use_nodes=True; nt=m.node_tree; p=next(n for n in nt.nodes if n.type=='BSDF_PRINCIPLED')
    p.inputs['Base Color'].default_value=(*cor,1); p.inputs['Roughness'].default_value=rug; p.inputs['Metallic'].default_value=metal
    if attr:
        a=nt.nodes.new('ShaderNodeVertexColor'); a.layer_name='Cor'; nt.links.new(a.outputs[0],p.inputs['Base Color'])
        if transl:
            t=nt.nodes.new('ShaderNodeBsdfTranslucent'); mx=nt.nodes.new('ShaderNodeMixShader'); mx.inputs[0].default_value=transl
            out=next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'); nt.links.new(a.outputs[0],t.inputs[0])
            nt.links.new(p.outputs[0],mx.inputs[1]); nt.links.new(t.outputs[0],mx.inputs[2]); nt.links.new(mx.outputs[0],out.inputs[0])
    if bump:
        n=nt.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=escala; n.inputs['Detail'].default_value=8
        b=nt.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value=bump; nt.links.new(n.outputs[0],b.inputs['Height']); nt.links.new(b.outputs[0],p.inputs['Normal'])
    return m
def malha(nome,V,F,m=None,cor=None,suave=False):
    me=bpy.data.meshes.new(nome); me.from_pydata(V,[],F); me.update()
    if cor is not None:
        a=me.color_attributes.new('Cor','FLOAT_COLOR','CORNER'); n=len(F[0])
        c=np.repeat(np.c_[cor,np.ones(len(cor))],n,axis=0).astype(np.float32); a.data.foreach_set('color',c.ravel())
    if m: me.materials.append(m)
    if suave: me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
    return me
def folhas(P,N,tam,rng,along=1.6):
    """quadradinhos (folhas) com centro P e direcao N"""
    n=len(P); u=rng.normal(size=(n,3)); u-=N*(u*N).sum(1)[:,None]*.6; u/=np.linalg.norm(u,axis=1)[:,None]
    v=np.cross(N+rng.normal(size=(n,3))*.35,u); v/=np.linalg.norm(v,axis=1)[:,None]+1e-9
    t=(tam*rng.uniform(.6,1.3,n))[:,None]
    V=np.stack([P-u*t*along*.5,P+v*t*.5,P+u*t*along*.5,P-v*t*.5],1).reshape(-1,3)
    return V,np.arange(4*n).reshape(-1,4)
M={}
def mats():
    M['casca']=mat('casca',(.16,.085,.04),.95,bump=.8,escala=14); M['folha']=mat('folha',(.1,.3,.05),.6,attr=True,transl=.3)
    M['pedra']=mat('pedra',(.33,.31,.28),.9,attr=True,bump=.5,escala=9)
def tubo(V,F,a,b,ra,rb,k=7):
    a,b=Vector(a),Vector(b); d=(b-a).normalized(); x=d.orthogonal().normalized(); y=d.cross(x); i=len(V)
    for c,r in((a,ra),(b,rb)):
        for j in range(k): t=2*math.pi*j/k; V.append(tuple(c+x*math.cos(t)*r+y*math.sin(t)*r))
    for j in range(k): F.append((i+j,i+(j+1)%k,i+k+(j+1)%k,i+k+j))
def pinheiro(seed,h=2.0,dens=1.0):
    rng=np.random.default_rng(seed); V=[];F=[]; tubo(V,F,(0,0,-.05),(0,0,h*.95),.075,.012)
    P=[];N=[]; z=.32
    while z<h*.98:
        k=1-(z-.3)/(h-.3); R=.62*k**.85+.03; nb=int(6+8*k)
        for b in range(nb):
            t=2*math.pi*(b+rng.uniform(-.3,.3))/nb; L=R*rng.uniform(.8,1.1); q=int((26+110*L)*dens)
            s=rng.uniform(.05,1,q)**.8; lat=rng.normal(size=q)*.085*(1.15-s)*(.4+L*1.6)
            zz=z+.05-.33*L*s**1.4+rng.normal(size=q)*.012
            x=np.cos(t)*L*s-np.sin(t)*lat; y=np.sin(t)*L*s+np.cos(t)*lat
            P.append(np.c_[x,y,zz]); N.append(np.c_[np.cos(t)*.35+rng.normal(size=q)*.3,np.sin(t)*.35+rng.normal(size=q)*.3,np.ones(q)])
        z+=.085+.075*k
    P=np.concatenate(P);N=np.concatenate(N);N/=np.linalg.norm(N,axis=1)[:,None]
    r=np.hypot(P[:,0],P[:,1]); c=np.array([.03,.115,.045])*(1+rng.normal(size=len(P))*.22)[:,None]+np.array([.045,.1,.02])*np.clip(r*1.7,0,1)[:,None]
    return V,F,P,N,np.clip(c,0,1),.062
def carvalho(seed,h=1.75,tom=(.075,.2,.03),dens=1.0):
    rng=np.random.default_rng(seed); V=[];F=[]; tubo(V,F,(0,0,-.05),(0.02,0,h*.34),.11,.08); B=[(0,0,h*.66,.54)]
    for i in range(8):
        t=i*2.4+rng.uniform(-.3,.3); r=rng.uniform(.34,.52); z=h*rng.uniform(.38,.74); e=(math.cos(t)*r,math.sin(t)*r,z); tubo(V,F,(0.02,0,h*.28),e,.05,.015,5); B.append((*e,rng.uniform(.27,.38)))
    P=[];N=[];C=[]
    for x,y,z,r in B:
        q=int(5200*r*r*dens*2); d=rng.normal(size=(q,3)); d/=np.linalg.norm(d,axis=1)[:,None]; rr=r*(1-rng.uniform(0,.35,q)**1.5)
        # tufos
        g=np.sin(d[:,0]*9+x*20)*np.sin(d[:,1]*8+y*20)*np.sin(d[:,2]*9)
        p=d*(rr*(1+.13*g))[:,None]*[1,1,.82]+[x,y,z]; P.append(p);N.append(d); k=np.clip(.72+.4*(p[:,2]-h*.45)/(h*.55)+rng.normal(size=q)*.2+.2*g,.25,1.7); C.append(np.array(tom)*k[:,None]+np.array([.05,.04,0])*np.clip(k-1,0,1)[:,None])
    return V,F,np.concatenate(P),np.concatenate(N),np.clip(np.concatenate(C),0,1),.055
def arvore(nome,dados,seed=1):
    V,F,P,N,C,t=dados; rng=np.random.default_rng(seed+77); a=malha(nome+'t',V,F,M['casca'],suave=True)
    v,f=folhas(P,N,np.full(len(P),t),rng); b=malha(nome+'f',v.tolist(),f.tolist(),M['folha'],C); return a,b
def pedra(nome,seed,achat=.75):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5,radius=.42); o=bpy.context.object; me=o.data; me.name=nome; off=Vector((seed*7.3,seed*3.1,1))
    for v in me.vertices:
        d=v.co.normalized(); n=noise.noise(d*1.5+off)*.32+noise.noise(d*3.2+off)*.13+noise.noise(d*8+off)*.035
        c=noise.voronoi(d*1.7+off)[0]; n+=(c[1]-c[0])*.13; v.co=d*(.36*(1+n)); v.co.z=v.co.z*achat+.1; v.co.x*=1.15
    me.update(); a=me.color_attributes.new('Cor','FLOAT_COLOR','CORNER'); arr=[]
    for p in me.polygons:
        q=noise.noise(p.center*6+off); musgo=max(0,min(1,(p.normal.z-.55)*2.2+noise.noise(p.center*4+off)*1.3-.35)); b=.17+.09*q
        c=[b*1.04*(1-musgo)+.1*musgo,b*(1-musgo)+.2*musgo,b*.92*(1-musgo)+.035*musgo]
        for _ in p.loop_indices: arr+=[*c,1]
    a.data.foreach_set('color',arr); me.materials.append(M['pedra']); me.polygons.foreach_set('use_smooth',[False]*len(me.polygons)); bpy.context.scene.collection.objects.unlink(o); return me
def por(me,loc=(0,0,0),rot=0,esc=1,esz=None):
    o=bpy.data.objects.new(me.name,me); o.location=loc; o.rotation_euler=(0,0,rot); o.scale=(esc,esc,esz or esc); bpy.context.scene.collection.objects.link(o); return o
def render(p): bpy.context.scene.render.filepath=p; bpy.ops.render.render(write_still=True)
