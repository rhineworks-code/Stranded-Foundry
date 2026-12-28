"""glTF lesen, ohne Blender: Liste [(Name, Material, P, N, UV, Dreiecke)] in Metern, y oben"""
import json, numpy as np, os
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
CT={5120:'i1',5121:'u1',5122:'i2',5123:'u2',5125:'u4',5126:'f4'}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def lies(i):
    d=f'/home/claude/veg/mod/{i}/'; g=json.load(open(d+i+'.gltf')); bufs=[np.fromfile(d+b['uri'],'u1') for b in g['buffers']]
    def acc(k):
        a=g['accessors'][k]; bv=g['bufferViews'][a['bufferView']]; dt=np.dtype(CT[a['componentType']]); n=NC[a['type']]; o=bv.get('byteOffset',0)+a.get('byteOffset',0); st=bv.get('byteStride') or dt.itemsize*n
        b=bufs[bv['buffer']]
        if st==dt.itemsize*n: x=np.frombuffer(b,dt,a['count']*n,o).reshape(-1,n)
        else: x=np.lib.stride_tricks.as_strided(np.frombuffer(b,'u1',offset=o),(a['count'],dt.itemsize*n),(st,1)).copy().view(dt).reshape(-1,n)
        x=x.astype('f4') if a['componentType']!=5125 and a.get('normalized') is None and a['componentType']==5126 else x
        if a.get('normalized'): x=x.astype('f4')/np.iinfo(dt).max
        return x
    r=[]
    for nd in g['nodes']:
        if 'mesh' not in nd: continue
        for p in g['meshes'][nd['mesh']]['primitives']:
            A=p['attributes']; P=acc(A['POSITION']).astype('f4'); s=np.array(nd.get('scale',[1,1,1]),'f4')
            q=nd.get('rotation',[0,0,0,1]); x,y,z,w=q; R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]],'f4')
            N=acc(A['NORMAL']).astype('f4')@R.T; P=(P*s)@R.T
            r.append((nd['name'],g['materials'][p['material']]['name'],P,N,acc(A['TEXCOORD_0']).astype('f4'),acc(p['indices']).reshape(-1,3).astype('i8')))
    return r
def inseln(P,F):
    """zusammenhängende Teile (Punkte am gleichen Ort gelten als verbunden): Nummer je Dreieck"""
    _,u=np.unique(np.round(P*20000).astype('i8'),axis=0,return_inverse=True); u=u.ravel(); f=u[F]
    n=u.max()+1; m=coo_matrix((np.ones(len(f)*2,'u1'),(np.r_[f[:,0],f[:,1]],np.r_[f[:,1],f[:,2]])),shape=(n,n)); k,l=connected_components(m,False)
    return k,l[f[:,0]]
