"""Gera o index.pck novo: pega o pacote original e troca os scripts pelos de fonte/."""
import struct,sys,os,hashlib,glob
def ler(p):
    d=open(p,'rb').read(); assert d[:4]==b'GDPC'
    base=struct.unpack_from('<Q',d,24)[0]; o=struct.unpack_from('<Q',d,32)[0]
    n=struct.unpack_from('<I',d,o)[0]; o+=4; F={}
    for _ in range(n):
        l=struct.unpack_from('<I',d,o)[0]; o+=4; nome=d[o:o+l].rstrip(b'\0').decode(); o+=l
        off,sz=struct.unpack_from('<QQ',d,o); o+=32; fl=struct.unpack_from('<I',d,o)[0]; o+=4
        F[nome]=(d[base+off:base+off+sz],fl)
    return d[:112],F
def gravar(p,cab,F):
    dados=bytearray(); idx=bytearray(struct.pack('<I',len(F)))
    for nome,(c,fl) in F.items():
        while len(dados)%32: dados.append(0)
        b=nome.encode(); b+=b'\0'*(-len(b)%4)
        idx+=struct.pack('<I',len(b))+b+struct.pack('<QQ',len(dados),len(c))+hashlib.md5(c).digest()+struct.pack('<I',fl)
        dados+=c
    base=112
    while len(dados)%32: dados.append(0)
    cab=bytearray(cab); struct.pack_into('<Q',cab,24,base); struct.pack_into('<Q',cab,32,base+len(dados))
    open(p,'wb').write(cab+dados+idx)
if __name__=='__main__':
    orig,fonte,saida=sys.argv[1:4]; cab,F=ler(orig); pre='res://' if any(k.startswith('res://') for k in F) else ''
    n=0
    for q in glob.glob(fonte+'/**/*.gd',recursive=True):
        r=os.path.relpath(q,fonte)
        for x in (r+'.remap',r+'c'): F.pop(pre+x,None)
        F[pre+r]=(open(q,'rb').read(),0); n+=1
    extra=os.path.join(os.path.dirname(fonte.rstrip('/')) or '.','extra')
    for q in sorted(glob.glob(extra+'/*')): F[pre+'extra/'+os.path.basename(q)]=(open(q,'rb').read(),0)
    gravar(saida,cab,F); print('ok',n,'scripts,',len(F),'arquivos,',os.path.getsize(saida))
