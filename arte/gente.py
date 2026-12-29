from base import *
W,H,B=104,112,16
def par(o): return o
class P:
    def __init__(s): s.r=bpy.data.objects.new('raiz',None); bpy.context.scene.collection.objects.link(s.r)
    def add(s,o,m,suave=True):
        o.parent=s.r; o.data.materials.append(m); o.data.polygons.foreach_set('use_smooth',[suave]*len(o.data.polygons)); return o
    def bola(s,c,r,m,e=(1,1,1)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24,ring_count=14,radius=r,location=c); o=bpy.context.object; o.scale=e; return s.add(o,m)
    def cil(s,a,b,ra,rb,m,k=16,pontas=True):
        V=[];F=[]; tubo(V,F,a,b,ra,rb,k); F=[tuple(f) for f in F]; F+= [tuple(range(k-1,-1,-1)),tuple(range(k,2*k))]
        me=bpy.data.meshes.new('c'); me.from_pydata(V,[],F); me.update(); o=bpy.data.objects.new('c',me); bpy.context.scene.collection.objects.link(o); s.add(o,m)
        if pontas: s.bola(a,ra,m); s.bola(b,rb,m)
        return o
    def cubo(s,c,t,m,rot=(0,0,0),bev=.01):
        bpy.ops.mesh.primitive_cube_add(size=1,location=c,rotation=rot); o=bpy.context.object; o.scale=t; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
        b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=2; return s.add(o,m,False)
CORES={'villager':((.05,.16,.42),(.17,.1,.05)),'lumber':((.42,.05,.03),(.08,.1,.16)),'quarry':((.24,.25,.27),(.14,.09,.05)),'gold':((.55,.3,.04),(.12,.09,.07)),'farm':((.14,.33,.07),(.3,.2,.1))}
def pessoa(papel,ferr,pose):
    limpar(); mats(); cena(W*3,H*3,64,sol=5,ceu=.8); e=math.radians(30); camera((0,0,(H/2-B)/PPU/math.cos(e)),max(W,H)/PPU)
    pele=mat('pele',(.62,.34,.2),.55); cam=mat('cam',CORES[papel][0],.85,bump=.25,escala=60); cal=mat('cal',CORES[papel][1],.9); couro=mat('couro',(.13,.06,.025),.6); cab=mat('cab',(.1,.045,.02),.8)
    mad=mat('mad',(.32,.17,.07),.7); aco=mat('aco',(.55,.58,.62),.3,.85); palha=mat('palha',(.72,.5,.16),.85,bump=.5,escala=50); olho=mat('olho',(.01,.01,.01),.3); avental=mat('av',(.5,.42,.3),.9)
    p=P(); d={'a':.13,'b':-.13}.get(pose,0); inc=.0; alt=.0
    if pose=='baixo': inc=.1
    T=lambda x,y,z:(x+inc*(z-.4)*1.6,y,z+alt)
    for y,s in((.075,1),(-.075,-1)):
        q=(0,y,.42); jo=(d*s*.7+.03,y*1.1,.22); pe=(d*s,y*1.15,.055 if d*s>=0 else .1)
        p.cil(q,jo,.068,.058,cal); p.cil(jo,pe,.056,.05,cal); p.bola((pe[0]+.035,pe[1],pe[2]-.012),.062,couro,(1.45,.95,.75)); p.cil((pe[0],pe[1],pe[2]+.03),(pe[0],pe[1],pe[2]+.11),.06,.062,couro,pontas=False)
    p.cil(T(0,0,.44),T(0,0,.7),.135,.125,cam); p.bola(T(0,0,.72),.125,cam,(1,1.15,.7)); p.cil(T(0,0,.36),T(0,0,.47),.165,.14,cam,pontas=False)
    p.cil(T(0,0,.455),T(0,0,.5),.146,.145,couro,pontas=False); p.cubo(T(.145,0,.477),(.02,.05,.05),aco)
    if papel in('farm','gold','quarry'): p.cubo(T(.12,0,.56),(.04,.17,.2),avental)
    p.cil(T(0,0,.76),T(.01,0,.83),.05,.05,pele)
    hz=T(.03,0,.93); p.bola(hz,.122,pele,(.95,.92,1.05)); p.bola((hz[0]+.118,0,hz[2]-.01),.026,pele)
    for y in(.045,-.045): p.bola((hz[0]+.108,y,hz[2]+.025),.0145,olho)
    p.bola((hz[0]-.025,0,hz[2]+.03),.127,cab,(.95,1,1))
    p.bola((hz[0]+.002,0,hz[2]+.0),.121,pele,(1.0,.88,.96))
    if papel in('lumber','quarry','gold'): p.bola((hz[0]+.05,0,hz[2]-.07),.082,cab,(.95,1,.85))
    if papel=='farm': p.cil((hz[0],0,hz[2]+.06),(hz[0],0,hz[2]+.075),.24,.235,palha,28,False); p.cil((hz[0],0,hz[2]+.07),(hz[0],0,hz[2]+.17),.125,.095,palha,24,False); p.cil((hz[0],0,hz[2]+.078),(hz[0],0,hz[2]+.1),.128,.122,couro,24,False)
    elif papel in('gold','quarry'):
        cap=mat('capa',(.7,.45,.05) if papel=='gold' else (.35,.36,.38),.35,.5); p.bola((hz[0],0,hz[2]+.055),.138,cap,(1,1,.72)); p.cil((hz[0],0,hz[2]+.045),(hz[0],0,hz[2]+.06),.165,.16,cap,24,False)
        lz=mat('luz',(1,.85,.4)); n=next(n for n in lz.node_tree.nodes if n.type=='BSDF_PRINCIPLED'); n.inputs['Emission Color'].default_value=(1,.8,.35,1); n.inputs['Emission Strength'].default_value=2; p.bola((hz[0]+.13,0,hz[2]+.1),.03,lz)
    elif papel=='lumber': g=mat('g',(.3,.03,.02),.95); p.bola((hz[0]-.01,0,hz[2]+.07),.128,g,(1,1,.75)); p.cil((hz[0]-.005,0,hz[2]+.045),(hz[0]-.005,0,hz[2]+.085),.131,.131,mat('g2',(.5,.45,.38)),24,False)
    else: g=mat('g',(.05,.11,.26),.9); p.bola((hz[0]-.03,0,hz[2]+.085),.13,g,(1.1,1.05,.55)); p.cubo((hz[0]+.09,0,hz[2]+.075),(.1,.18,.015),g)
    # bracos e ferramenta
    om=[T(0,.155,.71),T(0,-.155,.71)]
    if pose=='cima': m1,m2,ini,fim=(.1,.05,.99),(.13,-.05,.88),(.2,0,.72),(-.12,0,1.3)
    elif pose=='baixo': m1,m2,ini,fim=(.38,.05,.55),(.29,-.05,.6),(.2,0,.66),(.72,0,.3)
    else: m1,m2,ini,fim=(.02-d*.9,.2,.42),(.13+d*.5,-.19,.5),(.2+d*.5,-.19,.36),(-.06+d*.5,-.21,.98)
    for o,m in zip(om,(m1,m2)):
        co=tuple((np.array(o)+np.array(m))/2+np.array([-.05,.045*np.sign(o[1]),-.03])); p.cil(o,co,.056,.046,cam); p.cil(co,m,.043,.036,pele); p.bola(m,.046,pele)
    a,b=np.array(ini),np.array(fim); p.cil(tuple(a),tuple(b),.017,.017,mad,10); dv=(b-a)/np.linalg.norm(b-a)
    fr=np.cross([0,1,0],dv); fr*=1 if pose in('cima','baixo') else 1
    if pose=='cima': fr=np.array([-.3,0,-1.]) ; fr/=np.linalg.norm(fr); fr=np.cross([0,1,0],dv)
    if pose=='baixo': fr=np.cross([0,1,0],dv)
    fr=-fr if fr[2]>0 and pose=='baixo' else fr
    if pose=='cima' and fr[0]>0 and False: fr=-fr
    c=a+dv*(np.linalg.norm(b-a)-.03)
    def lam(pts,esp):
        V=[tuple(c+fr*x+dv*z+np.array([0,s*esp*k,0])) for s in(1,-1) for x,z,k in pts]; n=len(pts); F=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
        me=bpy.data.meshes.new('l'); me.from_pydata(V,[],F); me.update(); o=bpy.data.objects.new('l',me); bpy.context.scene.collection.objects.link(o); p.add(o,aco,False)
    if ferr=='machado': lam([(-.05,.03,1),(.04,.03,1),(.16,.1,.15),(.18,0,.1),(.15,-.1,.15),(.04,-.035,1),(-.05,-.03,1)],.026)
    if ferr=='picareta': lam([(-.22,-.05,.2),(-.1,.03,.8),(0,.05,1),(.1,.03,.8),(.24,-.06,.15),(.1,-.015,.8),(0,-.005,1),(-.1,-.015,.8)],.024)
    if ferr=='enxada': lam([(-.02,.03,1),(.05,.03,1),(.17,-.03,1.6),(.16,-.06,1.6),(.04,-.01,1),(-.02,-.02,1)],.045)
    if ferr=='martelo': lam([(-.1,.045,1),(.1,.045,1),(.1,-.045,1),(-.1,-.045,1)],.04)
    p.r.rotation_euler=(0,0,math.radians(-22)); return p
if __name__=='__main__':
    for papel,f in [('villager','machado'),('villager','picareta'),('villager','martelo'),('lumber','machado'),('quarry','picareta'),('gold','picareta'),('farm','enxada')]:
        for pose in('pe','a','b','cima','baixo'):
            pessoa(papel,f,pose); render('/home/claude/arte/out/g_%s_%s_%s.png'%(papel,f,pose))
