from base import *
import sys
# tela: 176x208 px do jogo, em 2x; a base do objeto fica 20px acima do fundo
W,H,B=176,208,20
def prep(sm=72):
    limpar(); mats(); cena(W*2,H*2,sm)
    # origem na tela: centro-x, B px do fundo -> alvo deslocado para cima
    up=(H/2-B)/PPU; e=math.radians(30); camera((0,0,up/math.cos(e)),max(W,H)/PPU)
L={'pinho0':lambda:pinheiro(3,2.15),'pinho1':lambda:pinheiro(11,1.8),'pinho2':lambda:pinheiro(23,2.4),'carv0':lambda:carvalho(5),'carv1':lambda:carvalho(9,1.9,(.1,.21,.025)),'carv2':lambda:carvalho(14,1.6,(.17,.19,.025))}
for n,f in L.items():
    prep(); a,b=arvore(n,f()); por(a);por(b); render('//../home/claude/arte/out/%s.png'%n if 0 else '/home/claude/arte/out/%s.png'%n)
for i in range(3):
    prep(); por(pedra('p',i+1),(0,0,0),i*1.3,[.95,.8,1.05][i])
    if i!=1: por(pedra('q',i+5),(.42,-.25,-.03),2,.4)
    render('/home/claude/arte/out/pedra%d.png'%i)
prep(); V=[];F=[]; tubo(V,F,(0,0,-.03),(0,0,.17),.15,.115,14); por(malha('toco',V,F,M['casca'],suave=True))
for r,z,c in((.115,.17,(.55,.33,.14)),(.075,.172,(.42,.23,.09)),(.045,.174,(.55,.33,.14))):
    bpy.ops.mesh.primitive_circle_add(vertices=20,radius=r,fill_type='NGON',location=(0,0,z)); bpy.context.object.data.materials.append(mat('t',c))
render('/home/claude/arte/out/toco.png')
