"""Contorno e cores: deixa as artes do Blender no mesmo estilo dos predios."""
from PIL import Image,ImageFilter,ImageEnhance; import numpy as np,json,glob,os
S='/home/claude/valdor/extra/'
for q in glob.glob('/home/claude/arte/out/*.png'):
    n=os.path.basename(q)[:-4]
    if n.startswith(('t_','terreno')): continue
    im=Image.open(q).convert('RGBA'); gen=n.startswith(('g_','carga'))
    al=im.getchannel('A'); rgb=im.convert('RGB'); rgb=ImageEnhance.Color(rgb).enhance(1.3 if gen else 1.35); rgb=ImageEnhance.Contrast(rgb).enhance(1.22 if gen else 1.18); rgb=ImageEnhance.Brightness(rgb).enhance(1.05 if gen else 1.22)
    r=9 if gen else 5; g=al.filter(ImageFilter.MaxFilter(r)).filter(ImageFilter.GaussianBlur(1.0)); a=np.asarray(al,np.float32)[...,None]/255; o=np.asarray(g,np.float32)[...,None]/255*(.95 if gen else .7)
    cor=np.array([34,18,10] if gen else [14,24,10],np.float32); c=np.asarray(rgb,np.float32); A=a+o*(1-a); C=(c*a+cor*o*(1-a))/np.maximum(A,1e-4); C=np.where(A>.002,C,cor)
    Image.fromarray(np.concatenate([C,A*255],-1).clip(0,255).astype(np.uint8)).save(S+n+'.webp',quality=90,method=6,exact=True)
im=Image.open('/home/claude/arte/out/terreno.png').convert('RGB'); a=np.asarray(im,np.float32); W,H=im.size
az=(a[...,2]>a[...,1]*.97)&(a[...,2]>a[...,0]*1.13)&(a[...,2]>70); mk=np.asarray(Image.fromarray((az*255).astype(np.uint8)).filter(ImageFilter.MedianFilter(7)).filter(ImageFilter.GaussianBlur(3)),np.float32)[...,None]/255
print('agua',az.mean())
e=ImageEnhance.Brightness(ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(1.38)).enhance(1.12)).enhance(1.13); b=np.asarray(e,np.float32); b=b*(1-mk)+a*np.array([.52,.98,1.22],np.float32)*mk
s=np.asarray(Image.fromarray((mk[...,0]*255).astype(np.uint8)).resize((W//2,H//2)))>250; ys,xs=np.where(s); rng=np.random.default_rng(4); k=rng.choice(len(xs),90,replace=False)
json.dump([[round(xs[i]*2/W*3800-1900),round(ys[i]*2/H*2350-647)] for i in k],open(S+'agua.json','w'))
y,x=np.mgrid[0:H,0:W]; d=np.minimum(np.minimum(x,W-1-x)/W*3800,np.minimum(y,H-1-y)/H*2350); m=np.clip(d/260,0,1); m=(m*m*(3-2*m))[...,None]
b=b*m+np.array([26,42,18],np.float32)*(1-m); Image.fromarray(b.clip(0,255).astype(np.uint8)).save(S+'terreno.webp',quality=86,method=6)
