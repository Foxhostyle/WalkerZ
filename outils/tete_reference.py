#!/usr/bin/env python3
"""Fabrique scripts/vitrine/tete_ref.gd : la forme de la tête des personnages.

Référence : le maillage de base de MakeHuman (CC0), à télécharger soi-même :
  https://github.com/makehumancommunity/makehuman  ->  makehuman/data/3dobjs/base.obj

Usage : python3 outils/tete_reference.py chemin/vers/base.obj
(il faut numpy ; compter une à deux minutes)

Ce que fait l'outil :
 1. garde la tête du modèle, la met à l'échelle du jeu et aligne les yeux, le nez, la bouche et
    le menton sur le « visage type » que le jeu dessine (voir perso_maillage.gd) ;
 2. bouche les yeux par deux globes, referme la bouche, efface les oreilles (le jeu pose les siennes) ;
 3. mesure, rang par rang, la distance de la peau à l'axe vertical de la tête ;
 4. fait rentrer le dessous de la mâchoire dans le cou du jeu, et écrit la carte.
"""
import sys, base64
import numpy as np

def rayons(V,T,O,D,chunk=64):
    """Pour chaque rayon (O[i],D[i]) : liste triée des distances d'impact."""
    A=V[T[:,0]];E1=V[T[:,1]]-A;E2=V[T[:,2]]-A
    out=[]
    for i in range(len(D)):
        d=D[i];o=O[i]
        P=np.cross(d,E2);det=(E1*P).sum(1)
        ok=abs(det)>1e-12
        inv=np.where(ok,1/np.where(ok,det,1),0)
        Tv=o-A;u=(Tv*P).sum(1)*inv
        Q=np.cross(Tv,E1);v=(Q@d)*inv
        t=(E2*Q).sum(1)*inv
        m=ok&(u>=-1e-9)&(v>=-1e-9)&(u+v<=1+1e-9)&(t>1e-6)
        out.append(np.sort(t[m]))
    return out

def lire(chemin):
    V=[];F=[];g=None
    for l in open(chemin):
        if l.startswith('v '): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith('g '): g=l.split()[1]
        elif l.startswith('f ') and g=='body':
            F.append([int(t.split('/')[0])-1 for t in l.split()[1:]])
    V=np.array(V);T=[]
    for f in F:
        for i in range(1,len(f)-1): T.append([f[0],f[i],f[i+1]])
    T=np.array(T)
    return V,T[V[T][:,:,1].max(1)>5.9]

V,T=lire(sys.argv[1])
RY=[5.9,6.165,6.60,6.85,7.284,8.49]
JY=[-0.127,-0.101,-0.0588,-0.0352,0.013,0.1336]
W=np.empty_like(V)
W[:,0]=V[:,0]*0.1007
W[:,1]=np.interp(V[:,1],RY,JY)
W[:,2]=-(V[:,2]-0.57)*0.1
def sphere(c,r,n=10):
    P=[];F=[]
    for j in range(n+1):
        a=np.pi*j/n
        for k in range(2*n):
            b=np.pi*k/n;P.append(c+r*np.array([np.sin(a)*np.cos(b),np.cos(a),np.sin(a)*np.sin(b)]))
    for j in range(n):
        for k in range(2*n):
            a0=j*2*n+k;a1=j*2*n+(k+1)%(2*n);F+= [[a0,a1,a0+2*n],[a1,a1+2*n,a0+2*n]]
    return np.array(P),np.array(F)
for s in (-1,1):
    P,F=sphere(np.array([s*0.30775*0.1007,0.013,-(1.245-0.57)*0.1]),0.0148)
    T=np.vstack([T,F+len(W)]);W=np.vstack([W,P])
NL,NK=128,256
BAS,HAUT,SOL=0.114,0.1336,-0.101
def hauteur(dy): return max(dy*BAS,SOL) if dy<0 else dy*HAUT
Y=np.array([hauteur(-np.cos(np.pi*j/NL)) for j in range(NL+1)])
R=np.zeros((NL+1,NK));M=np.zeros((NL+1,NK),bool)
D=np.array([[np.cos(2*np.pi*k/NK),0,np.sin(2*np.pi*k/NK)] for k in range(NK)])
for j in range(NL+1):
    y=min(Y[j],HAUT-0.0006)
    H=rayons(W,T,np.tile([0,y,0.0],(NK,1)),D)
    for k in range(NK):
        r=H[k][-1] if len(H[k]) else 0.0
        p=D[k]*r
        if abs(p[0])>0.064 and -0.085<y<0.045 and -0.015<p[2]<0.085: M[j,k]=True
        R[j,k]=r
jj,kk=np.meshgrid(np.arange(NL+1),np.arange(NK),indexing='ij')
bb=2*np.pi*kk/NK;yy=Y[jj]
Bo=(abs(0.11*np.cos(bb))<0.046)&(yy<-0.045)&(yy>-0.072)&(np.sin(bb)<0)
def voisins(A,f):
    return f(f(np.roll(A,1,1),np.roll(A,-1,1)),f(f(np.roll(A,1,0),np.roll(A,-1,0)),A))
C=R.copy()
for _ in range(3): C=voisins(C,np.maximum)
for _ in range(3): C=voisins(C,np.minimum)
R[Bo]=C[Bo]
for _ in range(4): M=M|np.roll(M,1,1)|np.roll(M,-1,1)|np.roll(M,1,0)|np.roll(M,-1,0)
B=R.copy()
for j in range(NL+1):
    ks=np.nonzero(~M[j])[0]
    if len(ks)<NK: B[j]=np.interp(np.arange(NK),ks,R[j,ks],period=NK)
for _ in range(800):
    N=(np.roll(B,1,1)+np.roll(B,-1,1)+np.roll(B,1,0)+np.roll(B,-1,0))/4
    B[M]=N[M]
R=B
def flou(R,n):
    for _ in range(n):
        Rp=np.vstack([R[:1],R,R[-1:]])
        R=(Rp[:-2]+2*R+Rp[2:])/4
        R=(np.roll(R,1,1)+2*R+np.roll(R,-1,1))/4
    return R
jsol=int(np.nonzero(Y>SOL+1e-6)[0][0])   # premier rang au-dessus du dessous plat
Rf=flou(R[jsol:],1)
R[jsol:]=Rf
# Sous la mâchoire, l'arrière et les côtés rentrent dans le cou du jeu (une ellipse centrée 2 cm en arrière).
for j in range(jsol,NL+1):
    t=np.clip((-0.05-Y[j])/0.04,0,1);t=t*t*(3-2*t)
    if t<=0: break
    for k in range(NK):
        b=2*np.pi*k/NK;c,sn=np.cos(b),np.sin(b)
        A=(c/0.044)**2+(sn/0.048)**2;Bq=-2*0.02*sn/0.048**2;Cq=(0.02/0.048)**2-1
        cou=(-Bq+np.sqrt(Bq*Bq-4*A*Cq))/(2*A)
        w=np.clip((sn+0.55)/0.5,0,1);w=w*w*(3-2*w)
        R[j,k]=R[j,k]+(min(cou,R[j,k])-R[j,k])*t*w
for j in range(jsol):   # le dessous : le contour du premier rang, rétréci jusqu'à l'axe
    R[j]=R[jsol]*np.sin(np.pi*j/NL)/np.sin(np.pi*jsol/NL)
for j in range(NL-3,NL+1): R[j]=R[NL-4]*np.sin(np.pi*j/NL)/np.sin(np.pi*(NL-4)/NL)
q=np.round(R/5e-6).astype('<u2')
b=base64.b64encode(q.tobytes()).decode()
src='''extends RefCounted
## La forme d'une tête humaine, mesurée sur un modèle public : le maillage de base de MakeHuman
## (makehumancommunity.org), publié en CC0 par ses auteurs (Data Collection AB, Joel Palmius,
## Jonas Hauquier). Seule la tête a été gardée, sans les oreilles, et remise à l'échelle pour que
## les yeux, le nez et la bouche tombent là où le jeu les dessine.
##
## La carte donne, pour chaque hauteur (un rang) et chaque angle autour de l'axe vertical de la
## tête, la distance de la peau à cet axe. Elle est produite par outils/tete_reference.py.

const RANGS := 128      # du dessous du menton (0) au sommet du crâne (128)
const ANGLES := 256     # autour de l'axe ; le visage regarde vers -Z
const BAS := 0.114      # sous le centre, la hauteur d'un point est (part verticale de la direction) * BAS...
const HAUT := 0.1336    # ... et au-dessus, * HAUT
const SOL := -0.101     # le dessous du menton, plat
const PAS := 0.000005   # une unité de la carte, en mètres

static var _carte := PackedFloat32Array()


## Distance à l'axe pour une direction donnée depuis le centre de la tête.
static func rayon(d: Vector3) -> float:
	if _carte.is_empty():
		var octets := Marshalls.base64_to_raw(DONNEES)
		_carte.resize(octets.size() / 2)
		for n in _carte.size():
			_carte[n] = octets.decode_u16(n * 2) * PAS
	var fj := acos(clampf(-d.y, -1.0, 1.0)) / PI * RANGS
	var fk := fposmod(atan2(d.z, d.x) / TAU, 1.0) * ANGLES
	var j := mini(int(fj), RANGS - 1)
	var k := int(fk) % ANGLES
	var k2 := (k + 1) % ANGLES
	var tj := fj - j
	var tk := fk - floorf(fk)
	var a := lerpf(_carte[j * ANGLES + k], _carte[j * ANGLES + k2], tk)
	var b := lerpf(_carte[(j + 1) * ANGLES + k], _carte[(j + 1) * ANGLES + k2], tk)
	return lerpf(a, b, tj)


## Hauteur du point de la peau, pour la même direction.
static func hauteur(d: Vector3) -> float:
	return maxf(d.y * BAS, SOL) if d.y < 0.0 else d.y * HAUT


const DONNEES := "@@"
'''.replace('@@',b)
import os
sortie=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','scripts','vitrine','tete_ref.gd')
open(sortie,'w').write(src)
print('écrit :',os.path.normpath(sortie))
