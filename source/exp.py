
import adsk.core, adsk.fusion, os, json, time, array
D=r"C:\Users\Tej Lilboy\Documents\Projects\SabotSim\source"
SKIP=('Unused_and_Render','Fit_Check_Placeholders')
def go(doc,tag,limit=22):
    t0=time.time(); app=adsk.core.Application.get(); F=adsk.fusion
    dd=[app.documents.item(i) for i in range(app.documents.count) if app.documents.item(i).name==doc][0]
    r=F.Design.cast(dd.products.itemByProductType('DesignProductType')).rootComponent
    J=[]
    for o in r.allOccurrences:
        p=o.fullPathName
        if any(s in p for s in SKIP): continue
        q=o; ok=True
        while q:
            if not q.isLightBulbOn and not q.name.startswith('Gripper'): ok=False
            q=q.assemblyContext
        if ok: J+=[(p,o,i) for i in range(o.bRepBodies.count)]
    sf=os.path.join(D,tag+'.json')
    st=json.load(open(sf)) if os.path.exists(sf) else {'i':0,'off':0,'parts':[],'bad':0,'col':{}}
    f=open(os.path.join(D,tag+'.bin'),'r+b' if st['i'] else 'wb'); f.seek(st['off'])
    while st['i']<len(J) and time.time()-t0<limit:
        p,o,i=J[st['i']]; st['i']+=1; b=o.bRepBodies.item(i)
        if not b.isLightBulbOn: continue
        g={}
        for q in b.faces:
            m=q.meshManager.displayMeshes.bestMesh
            if not m:
                k=q.meshManager.createMeshCalculator(); k.setQuality(F.TriangleMeshQualityOptions.NormalQualityTriangleMesh); m=k.calculate()
            if not m or not m.triangleCount: st['bad']+=1; continue
            n=q.appearance.name
            if n not in st['col']:
                c=[adsk.core.ColorProperty.cast(x) for x in q.appearance.appearanceProperties]; c=[x for x in c if x and x.name=='Color' and x.value]
                st['col'][n]=[c[0].value.red,c[0].value.green,c[0].value.blue] if c else None
            a=g.setdefault(n,[array.array('f'),array.array('f'),array.array('i')]); z=len(a[0])//3
            a[0].extend(m.nodeCoordinatesAsFloat); a[1].extend(m.normalVectorsAsFloat); a[2].extend([x+z for x in m.nodeIndices])
        for ap,(v,nn,t) in g.items():
            st['parts'].append([p,i,b.name,ap,f.tell(),len(v)//3,len(t)//3]); f.write(v.tobytes()); f.write(nn.tobytes()); f.write(t.tobytes())
    st['off']=f.tell(); f.close(); json.dump(st,open(sf,'w'))
    print(tag,st['i'],'/',len(J),'MB %.1f'%(st['off']/1e6),'tris',sum(p[6] for p in st['parts']),'bad',st['bad'],'%.1fs'%(time.time()-t0))
