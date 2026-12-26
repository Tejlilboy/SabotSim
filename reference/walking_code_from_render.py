# Sabot rig + gait. Pure numpy, so it can be audited without Blender.
import math, numpy as np
S=.185
# ---------- rig (cm space)
LEG=['FL','FR','RL','RR']; G=['body','gun','fwR','fwL','piston','crank','link']+[l+s for l in LEG for s in('_c','_f','_t')]; gi={g:i for i,g in enumerate(G)}
def rot(ax,a):
    ax=np.array(ax,float);ax/=np.linalg.norm(ax);x,y,z=ax;c,s=np.cos(a),np.sin(a);C=1-c
    return np.array([[c+x*x*C,x*y*C-z*s,x*z*C+y*s],[y*x*C+z*s,c+y*y*C,y*z*C-x*s],[z*x*C-y*s,z*y*C+x*s,c+z*z*C]])
def about(p,Q): M=np.eye(4);M[:3,:3]=Q;M[:3,3]=np.array(p)-Q@np.array(p);return M
def tr(t): M=np.eye(4);M[:3,3]=t;return M
L={}
for l,h,f,k,ft in(('FL',(-5.5,-7.5),(-10.633,-8.59,8.),(-13.675,-11.632,14.144),(-15.152,-17.152,-.17)),('FR',(5.5,-7.5),(6.59,-12.633,8.),(9.632,-15.675,14.144),(15.152,-17.152,-.17)),('RL',(-5.5,7.5),(-6.59,12.633,8.),(-9.632,15.675,14.144),(-15.152,17.152,-.17)),('RR',(5.5,7.5),(10.633,8.59,8.),(13.675,11.632,14.144),(15.152,17.152,-.17))):
    h=np.array(h);d=np.array(ft[:2])-h;d/=np.linalg.norm(d);q=lambda p:np.array([(np.array(p[:2])-h)@d,p[2]])
    L[l]=dict(h=h,d=d,yaw=np.arctan2(d[1],d[0]),f=np.array(f),k=np.array(k),F=q(f),K=q(k),T=q(ft),ax=np.cross([d[0],d[1],0],[0,0,1]),foot=np.array(ft))
def ik(l,t):
    q=L[l];dx=np.array(t[:2])-q['h'];y=np.arctan2(dx[1],dx[0])-q['yaw'];y=(y+np.pi)%(2*np.pi)-np.pi
    r=np.hypot(*dx);a=np.linalg.norm(q['K']-q['F']);b=np.linalg.norm(q['T']-q['K']);w=np.array([r,t[2]])-q['F'];Dd=np.clip(np.linalg.norm(w),abs(a-b)+.05,a+b-.05)
    An=np.arccos(np.clip((a*a+Dd*Dd-b*b)/(2*a*Dd),-1,1));base=np.arctan2(w[1],w[0]);th=base+An
    kn=q['F']+a*np.array([np.cos(th),np.sin(th)]);tip=q['F']+Dd*np.array([np.cos(base),np.sin(base)])
    r0=q['K']-q['F'];r1=q['T']-q['K'];df=th-np.arctan2(r0[1],r0[0]);v=tip-kn;dt=np.arctan2(v[1],v[0])-np.arctan2(r1[1],r1[0])
    H=about((*q['h'],0),rot((0,0,1),y));Fm=H@about(q['f'],rot(q['ax'],df));Tm=Fm@about(q['k'],rot(q['ax'],dt-df));return H,Fm,Tm
def pose(pos,yaw,pitch,roll,feet,elev=0,spin=0,recoil=0):
    B=tr(pos)@about((0,0,8),rot((0,0,1),yaw)@rot((1,0,0),-pitch)@rot((0,1,0),roll));Bi=np.linalg.inv(B)
    M=[None]*len(G);M[0]=B;E=B@about((0,3.5,16.45),rot((1,0,0),-elev))@tr((0,recoil,0));M[1]=E
    M[2]=E@about((-1.335,8.897,16),rot((0,0,1),spin));M[3]=E@about((1.335,8.897,16),rot((0,0,1),-spin));M[4]=M[5]=M[6]=E
    for l in LEG:
        t=(Bi@np.array([*feet[l],1]))[:3];a=ik(l,t)
        for s,m in zip(('_c','_f','_t'),a): M[gi[l+s]]=B@m
    return M
SM=np.diag([S,S,S,1.]); SI=np.linalg.inv(SM)
def sstep(a,b,x): x=np.clip((x-a)/(b-a),0,1); return x*x*(3-2*x)
SPREAD=1.0
class GaitError(Exception): pass
SIDE=dict(FL='L',RL='L',FR='R',RR='R')
class Walk:
    """Diagonal walk. Rear-left then front-right, all four down, rear-right then front-left, all four down.
    path: t -> (x,y,yaw) metres, robot faces -Y at yaw 0."""
    START=dict(RL=0.,FR=.12,RR=.5,FL=.62); D=.72
    def __init__(s,path,T=2.,lift=.5,t0=0,ground=None):
        s.p=path;s.T=T;s.lift=lift;s.t0=t0;s.g=ground or (lambda x,y:0.)
    def home(s,l,t):
        x,y,w=s.p(t);f=L[l]['foot'][:2]*S*SPREAD;c,q=math.cos(w),math.sin(w)
        px,py=x+c*f[0]-q*f[1],y+q*f[0]+c*f[1];return np.array([px,py,float(s.g(px,py))-.03])
    def phase(s,l,t): # 0..1, swing first
        u=(t-s.t0)/s.T-s.START[l];n=math.floor(u);return n,u-n
    def air(s,l,t): return s.phase(l,t)[1]<1-s.D
    def foot(s,l,t):
        n,f=s.phase(l,t);w=1-s.D
        mid=lambda k:s.t0+(k+s.START[l]+w+s.D/2)*s.T   # middle of the stance after swing k
        if f>=w: return s.home(l,mid(n))
        a,b=s.home(l,mid(n-1)),s.home(l,mid(n));k=f/w;e=k*k*k*(k*(6*k-15)+10);p=a+(b-a)*e
        p[2]=max(p[2],a[2]+(b[2]-a[2])*e)+s.lift*math.sin(math.pi*k**.85)**1.3;return p
    def sway(s,t): # lean the body away from the foot that is lifting
        o=np.zeros(2)
        for l in LEG:
            n,f=s.phase(l,t);w=1-s.D;d=(f-w/2+.5)%1-.5;k=max(0,math.cos(min(abs(d)/.24,1)*math.pi/2))**2;o-=k*L[l]['foot'][:2]/22.9
        return o*.17
    def bob(s,t): return .035*math.sin(4*math.pi*((t-s.t0)/s.T-.08))
class Plant(Walk):
    """Standing still: all four feet locked."""
    def __init__(s,x=0,y=0,yaw=0,ground=None): Walk.__init__(s,lambda t:(x,y,yaw),ground=ground)
    def air(s,l,t): return False
    def foot(s,l,t): return s.home(l,0)
    def sway(s,t): return np.zeros(2)
    def bob(s,t): return .008*math.sin(1.7*t)
class Rise(Plant):
    """Comes up out of deep water: feet stay under the surface, whole machine lifts by off(t)."""
    under=True
    def __init__(s,off,ground=None): Plant.__init__(s,ground=ground);s.off=off
    def home(s,l,t): p=Walk.home(s,l,0);p[2]+=s.off(t);return p
    def foot(s,l,t): return s.home(l,t)
def line(v,x0=0,y0=0,yaw=0,tz=0): return lambda t:(x0+math.sin(yaw)*v*(t-tz),y0-math.cos(yaw)*v*(t-tz),yaw)
SM=np.diag([S,S,S,1.]);SI=np.linalg.inv(SM)
def rstate(q):
    """q: dict(walk,t,z,pitch,roll,elev,spin,recoil) -> group matrices in metres + foot targets"""
    w=q['walk'];t=q['t'];x,y,yw=w.p(t);yw0=yw;c,n=math.cos(yw),math.sin(yw);o=w.sway(t);feet={l:w.foot(l,t) for l in LEG}
    gz=np.mean([w.home(l,t)[2]+.03 for l in LEG]);z=gz+q.get('z',0)+w.bob(t)
    M=pose(((x+c*o[0]-n*o[1])/S,(y+n*o[0]+c*o[1])/S,z/S),yw+q.get('byaw',0),q.get('pitch',0)+.05*o[1],q.get('roll',0)+.10*o[0],{l:feet[l]/S for l in LEG},q.get('elev',0),q.get('spin',0),q.get('recoil',0))
    return [SM@m@SI for m in M],feet
def audit(name,fn,t0,t1,fps=24,moving=None):
    """Raises GaitError on: two feet of one side in the air, a planted foot sliding, a foot missing its target, stepping without travelling."""
    T=np.arange(t0,t1+1e-6,1/fps/4);prev=None;slip=reach=0;steps=0;p0=p1=None;seen=[]
    for t in T:
        q=fn(t);w=q['walk'];tt=q['t'];M,ft=rstate(q);up=[l for l in LEG if w.air(l,tt)]
        for a in up:
            for b in up:
                if a<b and SIDE[a]==SIDE[b]: raise GaitError(f'{name} t={t:.2f}: {a}+{b} lifted together')
        if len(up)>2 or (len(up)==2 and set(up) not in ({'RL','FR'},{'RR','FL'})): raise GaitError(f'{name}: {up} lifted together, only opposite corners may')
        tip={l:(M[gi[l+'_t']]@np.array([*(L[l]['foot']*S),1]))[:3] for l in LEG}
        for l in LEG:
            reach=max(reach,np.linalg.norm(tip[l]-ft[l]))
            if prev and l not in up and l not in prev[1]: slip=max(slip,np.linalg.norm(tip[l]-prev[0][l]))
        if not seen or seen[-1]!=up:
            seen.append(up);steps+=len(up)
        prev=(tip,up);p1=np.array(w.p(tt)[:2]);p0=p1 if p0 is None else p0
    d=np.linalg.norm(p1-p0)
    if slip>.004 and not getattr(w,'under',False): raise GaitError(f'{name}: planted foot slides {slip*1000:.0f} mm per check')
    if reach>.02: raise GaitError(f'{name}: foot misses its target by {reach*1000:.0f} mm')
    if steps and d<.05: raise GaitError(f'{name}: stepping without moving')
    if moving and not steps: raise GaitError(f'{name}: should walk but does not step')
    return dict(shot=name,travel_m=round(float(d),2),steps=steps,slip_mm=round(slip*1000,2),miss_mm=round(reach*1000,2),order=['+'.join(u) for u in seen if u])
