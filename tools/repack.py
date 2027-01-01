import struct,sys,tarfile
src,kern,dst=sys.argv[1:4]
d=open(src,'rb').read(); K=open(kern,'rb').read()
pad=lambda b: b+bytes((-len(b))%4096)
ks,rs=struct.unpack_from('<2I',d,8)
ro=4096+len(pad(bytes(ks))); R=d[ro:ro+rs]
end=ro+len(pad(R))
h=bytearray(d[:4096]); struct.pack_into('<I',h,8,len(K))
body=bytes(h)+pad(K)+pad(R)+(b'SEANDROIDENFORCE' if d[end:end+16]==b'SEANDROIDENFORCE' else b'')
f=d[-64:]; vb=b''
if f[:4]==b'AVBf':
    osz,vo,vs=struct.unpack_from('>3Q',f,12); vb=d[vo:vo+vs]
    print('orig image size',osz,'vbmeta',vo,vs,'trailer',d[end:end+16])
    foot=bytearray(f); struct.pack_into('>3Q',foot,12,len(body),len(body),vs)
    body=pad(body+vb)
    out=body+bytes(len(d)-len(body)-64)+bytes(foot)
else:
    out=body+bytes(len(d)-len(body))
assert len(out)==len(d), 'image too large'
open(dst,'wb').write(out)
