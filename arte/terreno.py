from base import *
import sys
ESC=float(sys.argv[1]); SM=int(sys.argv[2]); OUT=sys.argv[3]
W,H=3800,2350
limpar(); mats(); cena(int(W*ESC),int(H*ESC),SM,False,sol=5.2,ceu=.68); bpy.context.scene.render.image_settings.file_format='PNG'
camera((11,-11,0),W/PPU)
rng=np.random.default_rng(42)
# ruido
def vn(x,y,s):
    r=np.random.default_rng(s).random((257,257)); xi=np.floor(x).astype(int); yi=np.floor(y).astype(int); fx=x-xi; fy=y-yi; fx=fx*fx*(3-2*fx); fy=fy*fy*(3-2*fy)
    g=lambda a,b:r[(a%256),(b%256)]; return (g(xi,yi)*(1-fx)+g(xi+1,yi)*fx)*(1-fy)+(g(xi,yi+1)*(1-fx)+g(xi+1,yi+1)*fx)*fy
def fbm(x,y,s,o=4):
    t=0;a=.5
    for i in range(o): t=t+a*vn(x*2**i,y*2**i,s+i); a*=.5
    return t/(1-.5**o)
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def fora(x,y): return np.hypot(np.maximum(np.maximum(-x,x-22),0),np.maximum(np.maximum(-y,y-22),0))
def lago(x,y): 
    n=(fbm(x*.16,y*.16,5)-.5)*.55
    return np.minimum(np.hypot((x-3)/15,(y-37)/9.5),np.hypot((x-22)/14,(y-46)/9))+n
CAM=[np.array(p,float) for p in ([(11,13.6),(14.5,15.2),(18.5,16.2),(23,16.8),(29,19.5),(36,19),(46,23),(60,24)],[(9.6,10),(6,8.4),(2.5,6.6),(-2,5.9),(-8,8),(-16,7),(-40,12)],[(11,8.8),(11.5,5),(10.8,1),(11.2,-3),(8.5,-8),(10,-20),(8,-45)])]
def dcam(x,y):
    d=np.full(np.shape(x),99.)
    for c in CAM:
        q=[c[0]]
        for i in range(len(c)-1):
            p0=c[max(i-1,0)];p1=c[i];p2=c[i+1];p3=c[min(i+2,len(c)-1)]
            for t in np.linspace(.1,1,10): q.append(.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3))
        for a,b in zip(q[:-1],q[1:]):
            ab=b-a; t=np.clip(((x-a[0])*ab[0]+(y-a[1])*ab[1])/(ab@ab+1e-9),0,1); d=np.minimum(d,np.hypot(x-a[0]-ab[0]*t,y-a[1]-ab[1]*t))
    return d
def alt(x,y):
    f=fora(x,y); k=ss(1.5,12,f); z=k*(fbm(x*.13,y*.13,11)-.42)*3.2
    mont=ss(7,24,np.maximum(-x,0)*.8+np.maximum(-y,0)*.8)*(.5+fbm(x*.2,y*.2,21)); z=z+mont*4.2*(1-ss(.5,3,3-np.minimum(dcam(x,y),3)))
    l=lago(x,y); z=np.maximum(z,-.16); m=ss(1.35,.95,l); z=z*(1-m)-m*.25-ss(1.02,.45,l)*1.7
    return z
N=520; g=np.linspace(-38,62,N); X,Y=np.meshgrid(g,g,indexing='ij'); Z=alt(X,Y)
V=np.stack([X.ravel(),-Y.ravel(),Z.ravel()],1); i=np.arange(N*N).reshape(N,N); F=np.stack([i[:-1,:-1].ravel(),i[:-1,1:].ravel(),i[1:,1:].ravel(),i[1:,:-1].ravel()],1)
me=malha('chao',V.tolist(),F.tolist()); me.polygons.foreach_set('use_smooth',[True]*len(F))
dc=dcam(X,Y); praca=np.hypot((X-11)/4.9,(Y-11.3)/4.5)+(fbm(X*.7,Y*.7,71)-.5)*.75; dirt=np.maximum(ss(1.0,.25,dc),ss(1.15,.55,praca)*.8); gx,gy=np.gradient(Z,g,g); inc=np.hypot(gx,gy); rock=ss(.55,1.0,inc)*ss(.4,1.5,Z); sand=ss(1.16,1.0,lago(X,Y))
a=me.color_attributes.new('Mask','FLOAT_COLOR','POINT'); a.data.foreach_set('color',np.stack([dirt,rock,sand,np.ones_like(dirt)],-1).astype(np.float32).ravel())
m=bpy.data.materials.new('chao'); m.use_nodes=True; nt=m.node_tree; L=nt.links; nn=nt.nodes; pr=next(n for n in nn if n.type=='BSDF_PRINCIPLED'); pr.inputs['Roughness'].default_value=.95
def ruido(s,d=6,r=.6):
    n=nn.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=s; n.inputs['Detail'].default_value=d; n.inputs['Roughness'].default_value=r; tc=nn.get('tc') or nn.new('ShaderNodeTexCoord'); tc.name='tc'; L.new(tc.outputs['Object'],n.inputs['Vector']); return n.outputs[0]
def rampa(f,pts):
    r=nn.new('ShaderNodeValToRGB'); e=r.color_ramp.elements
    while len(e)<len(pts): e.new(.5)
    for q,(p,c) in zip(e,pts): q.position=p; q.color=(*c,1)
    L.new(f,r.inputs[0]); return r.outputs[0]
def mistura(f,a,b):
    x=nn.new('ShaderNodeMix'); x.data_type='RGBA'; L.new(f,x.inputs[0]); L.new(a,x.inputs[6]); L.new(b,x.inputs[7]); return x.outputs[2]
def conta(op,a,b):
    x=nn.new('ShaderNodeMath'); x.operation=op
    for k,v in enumerate((a,b)):
        if isinstance(v,(int,float)): x.inputs[k].default_value=v
        else: L.new(v,x.inputs[k])
    return x.outputs[0]
vc=nn.new('ShaderNodeVertexColor'); vc.layer_name='Mask'; sp=nn.new('ShaderNodeSeparateColor'); L.new(vc.outputs[0],sp.inputs[0])
gr=mistura(rampa(ruido(.35,4),[(.36,(0,0,0)),(.64,(1,1,1))]),rampa(ruido(7,8,.7),[(.3,(.05,.115,.018)),(.7,(.125,.23,.035))]),rampa(ruido(9,8,.7),[(.3,(.1,.15,.025)),(.7,(.21,.27,.06))]))
te=rampa(ruido(6,10,.75),[(.3,(.12,.07,.035)),(.5,(.24,.15,.075)),(.72,(.36,.25,.14))]); ro=rampa(ruido(3,10,.75),[(.3,(.1,.095,.085)),(.7,(.34,.32,.29))]); ar=rampa(ruido(8,8),[(.3,(.36,.28,.16)),(.7,(.55,.45,.28))])
def masc(ch,forca=.9): 
    s=conta('ADD',sp.outputs[ch],conta('MULTIPLY',conta('SUBTRACT',ruido(2.4,9,.72),.5),forca)); return rampa(s,[(.42,(0,0,0)),(.6,(1,1,1))])
c=mistura(masc(0),gr,te); c=mistura(masc(1),c,ro); c=mistura(masc(2,.5),c,ar); L.new(c,pr.inputs['Base Color'])
b=nn.new('ShaderNodeBump'); b.inputs['Strength'].default_value=.55; b.inputs['Distance'].default_value=.12; L.new(ruido(11,10,.75),b.inputs['Height']); L.new(b.outputs[0],pr.inputs['Normal'])
me.materials.append(m); por(me)
# agua
wa=mat('agua',(.015,.10,.13),.06); p=next(n for n in wa.node_tree.nodes if n.type=='BSDF_PRINCIPLED'); p.inputs['Alpha'].default_value=.66; n=wa.node_tree.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=3.4; n.inputs['Detail'].default_value=6; bb=wa.node_tree.nodes.new('ShaderNodeBump'); bb.inputs['Strength'].default_value=.5; tc=wa.node_tree.nodes.new('ShaderNodeTexCoord'); wa.node_tree.links.new(tc.outputs['Object'],n.inputs['Vector']); wa.node_tree.links.new(n.outputs[0],bb.inputs['Height']); wa.node_tree.links.new(bb.outputs[0],p.inputs['Normal'])
por(malha('ag',[(-40,-65,-.32),(60,-65,-.32),(60,-22.5,-.32),(-40,-22.5,-.32)],[(0,1,2,3)],wa))
# capim e flores
def tufos(n,mn,mx,cond,cor,h,lam=5):
    x=rng.uniform(mn,mx,n);y=rng.uniform(mn,mx,n); k=cond(x,y); x=x[k];y=y[k]; z=alt(x,y); q=len(x)
    X_=np.repeat(x,lam)+rng.normal(size=q*lam)*.045; Y_=np.repeat(y,lam)+rng.normal(size=q*lam)*.045; Zz=np.repeat(z,lam); t=rng.uniform(0,6.28,q*lam); w=.013; hh=h*rng.uniform(.5,1.3,q*lam); lx=rng.normal(size=q*lam)*.045; ly=rng.normal(size=q*lam)*.045
    P1=np.stack([X_-np.cos(t)*w,-Y_-np.sin(t)*w,Zz],1);P2=np.stack([X_+np.cos(t)*w,-Y_+np.sin(t)*w,Zz],1);P3=np.stack([X_+lx,-Y_+ly,Zz+hh],1)
    c=np.array(cor)*np.repeat(rng.uniform(.65,1.45,q),lam)[:,None]*rng.uniform(.8,1.2,(q*lam,1)); por(malha('cap',np.stack([P1,P2,P3],1).reshape(-1,3).tolist(),np.arange(3*q*lam).reshape(-1,3).tolist(),M['folha'],np.clip(c,0,1)))
livre=lambda x,y:(dcam(x,y)>.75)&(np.hypot((x-11)/4.6,(y-11.3)/4.2)>.95)&(lago(x,y)>1.2)
mancha=lambda x,y:fbm(x*.5,y*.5,31)
tufos(42000,-3,25,lambda x,y:livre(x,y)&(mancha(x,y)+rng.normal(size=len(x))*.12>.5),(.1,.2,.03),.13)
tufos(60000,-22,45,lambda x,y:livre(x,y)&(fora(x,y)>.6),(.085,.17,.028),.2)
for cor in((.85,.82,.75),(.85,.6,.08),(.5,.16,.45),(.65,.07,.05)):
    n=1500; x=rng.uniform(-2,24,n);y=rng.uniform(-2,24,n); k=livre(x,y)&(vn(x*.7,y*.7,int(cor[0]*900+cor[1]*77))>.68); x=x[k];y=y[k]; P=np.stack([x,-y,alt(x,y)+.09],1); no=np.tile([.3,-.3,1.],(len(x),1)); no/=np.linalg.norm(no,axis=1)[:,None]
    v,f=folhas(P,no,np.full(len(x),.055),rng,1); por(malha('flor',v.tolist(),f.tolist(),M['folha'],np.tile(cor,(len(x),1))))
# cerca de madeira
md=mat('cerca',(.2,.115,.055),.9,bump=.6,escala=30); V=[];F2=[]; e0,e1=-.45,22.45
def lado(pt,porta):
    ts=np.arange(e0,e1+.01,(e1-e0)/20); ant=None
    for t in ts:
        ok=not(porta and porta[0]<t<porta[1]); x,y=pt(t); 
        if ok:
            tubo(V,F2,(x,-y,-.1),(x+rng.normal()*.01,-y,.36+rng.uniform(-.03,.04)),.045,.036,7)
            if ant is not None:
                for zz in(.15,.28): tubo(V,F2,(ant[0],-ant[1],zz+rng.normal()*.012),(x,-y,zz+rng.normal()*.012),.022,.022,5)
        ant=(x,y) if ok else None
lado(lambda t:(t,e0),(9.9,12.1)); lado(lambda t:(t,e1),None); lado(lambda t:(e0,t),(5,7.1)); lado(lambda t:(e1,t),(15.6,17.9)); por(malha('cerca',V,F2,md,suave=True))
# floresta
ar=[arvore('p%d'%k,pinheiro(s,h,.55),k) for k,(s,h) in enumerate([(3,2.15),(11,1.8),(23,2.4)])]+[arvore('c%d'%k,carvalho(s,h,t,.5),k+5) for k,(s,h,t) in enumerate([(5,1.75,(.075,.2,.03)),(9,1.9,(.1,.21,.025)),(14,1.6,(.17,.19,.025))])]
pd=[pedra('r%d'%k,k+1) for k in range(3)]
n=9000; x=rng.uniform(-30,56,n);y=rng.uniform(-30,56,n); f=fora(x,y); mi=np.where((x>22)|(y>22),3.4,1.5); u=(x-y)*48; v=(x+y)*24-528
k=(f>mi)&(np.abs(u)<2050)&(v>-1350)&(v<1420)&(lago(x,y)>1.22)&(dcam(x,y)>1.15)&(rng.random(n)<np.clip(.2+f*.075,0,.95)*np.clip((fbm(x*.18,y*.18,51)-.25)*2.6,.15,1)); x=x[k];y=y[k]
sel=[]; cel={}
for a,b in zip(x,y):
    q=(int(a/.72),int(b/.72))
    if any((q[0]+i,q[1]+j) in cel and math.hypot(cel[(q[0]+i,q[1]+j)][0]-a,cel[(q[0]+i,q[1]+j)][1]-b)<.72 for i in(-1,0,1) for j in(-1,0,1)): continue
    cel[q]=(a,b); sel.append((a,b))
S=np.array(sel); zz=alt(S[:,0],S[:,1]); tipo=fbm(S[:,0]*.12,S[:,1]*.12,61)
for (a,b),z,t in zip(sel,zz,tipo):
    pin=(t+rng.normal()*.09)>.5-min(z,3)*.05; me2=ar[rng.integers(0,3) if pin else 3+rng.integers(0,3)]; e=rng.uniform(.8,1.3); r=rng.uniform(0,6.28)
    for q in me2: por(q,(a,-b,z-.03),r,e)
print('arvores',len(sel))
n=260; x=rng.uniform(-22,45,n);y=rng.uniform(-22,45,n); k=(fora(x,y)>1)&(dcam(x,y)>.9)&(lago(x,y)>1.02); x=x[k];y=y[k]
for a,b,z in zip(x,y,alt(x,y)): por(pd[rng.integers(0,3)],(a,-b,z-.06),rng.uniform(0,6),rng.uniform(.25,1.1))
render(OUT)
