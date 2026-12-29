from gente import *
def prep():
    limpar(); mats(); cena(192,192,64,sol=5,ceu=.8); camera((0,0,.14),64/PPU)
prep(); p=P(); c=mat('c',(.2,.105,.045),.9,bump=.8,escala=25); d=mat('d',(.62,.4,.19),.7)
for y,z in((-.07,.08),(.07,.08),(0,.2)):
    p.cil((-.33,y,z),(.33,y,z),.075,.07,c,14,False); p.cil((.325,y,z),(.336,y,z),.062,.062,d,14,False)
p.r.rotation_euler=(0,0,.5); render('/home/claude/arte/out/carga_log.png')
prep()
for i,(x,y,e) in enumerate([(-.13,0,.45),(.13,.05,.4),(0,-.12,.36),(0,.02,.4)]): por(pedra('p%d'%i,i+2),(x,y,.0 if i<3 else .16),i,e)
render('/home/claude/arte/out/carga_rock.png')
prep(); p=P(); s=mat('s',(.36,.22,.1),.95,bump=.6,escala=40); o=mat('o',(1,.6,.06),.25,.9)
p.bola((0,0,.15),.19,s,(1,1,.85)); p.cil((0,0,.27),(0,0,.34),.09,.12,s,16,False); p.cil((0,0,.275),(0,0,.3),.096,.096,mat('k',(.1,.04,.02)),16,False)
for i in range(16): p.bola((.075*math.cos(i*2.4)*(i%4)/3,.075*math.sin(i*2.4)*(i%4)/3,.35+.012*(i%3)),.032,o,(1,1,.6))
render('/home/claude/arte/out/carga_gold.png')
prep(); p=P(); t=mat('t',(.8,.52,.12),.7); rng=np.random.default_rng(2)
for i in range(46):
    a=rng.uniform(0,6.28); r=rng.uniform(0,1)**.5; x,y=math.cos(a)*r,math.sin(a)*r; p.cil((x*.12,y*.12,0),(x*.05,y*.05,.2),.008,.008,t,5,False); p.cil((x*.05,y*.05,.2),(x*.2,y*.2,.4),.008,.02,t,5); 
p.cil((0,0,.185),(0,0,.22),.066,.066,mat('k',(.4,.05,.03)),16,False); render('/home/claude/arte/out/carga_food.png')
