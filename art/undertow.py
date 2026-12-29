"""Original, deterministic one-shot instruments. No downloaded samples."""
from pathlib import Path
import wave
import numpy as np
rate=44100
out=Path(__file__).resolve().parent.parent/'assets'
r=np.random.default_rng(4173)
time=np.arange(int(rate*1.46))/rate
def filtered(n):
    return np.convolve(r.standard_normal(time.shape), np.ones(n),'same') / n**.5
def skin(start,pitch,sweep,decay):
    t=(time-start).clip(0)
    return np.sin(2*np.pi*(pitch*t+sweep*(1-np.exp(-28*t))))*np.exp(-t*decay)
def grit(start,width,speed):
    t=time-start
    return (t>0)*filtered(width)*np.exp(-speed*t.clip(0))
def overtone(start,pitch,sustain=1):
    return sum(a*skin(start,pitch*f,.09,d/sustain) for a,f,d in [(1,1,5),(.36,1.007,4),(.55,2.08,7),(.21,2.96,18),(.33,3.84,17),(.15,5.51,24)])
def bump(start,pitch):
    return skin(start,pitch,5.,15)+skin(start,pitch*1.7,6.,22)*.48+grit(start,20,24)*.22
def save(name,x,secs,amp=.86):
    x=x[:int(rate*secs)]
    x=np.tanh(x/np.percentile(np.abs(x),99.87)*1.06)
    x*=amp/np.abs(x).max()
    x[:16]*=np.linspace(0,1,16)
    x[-1200:]*=np.linspace(1,0,1200)
    with wave.open(str(out/(name+'.wav')),'wb') as w:
        w.setparams((1,2,rate,len(x),'NONE','not compressed'))
        w.writeframes((x*32767).astype('<i2').tobytes())
# Shell ridge, stick impact and a falling copper resonance.
save('rebound',.93*bump(.008,88)+.64*overtone(.008,684,.9)+.28*overtone(.027,1040,.61)+.84*grit(0,2,64)+.52*bump(.102,122),.71)
save('armor',.7*grit(.0,2,69)+.5*bump(.01,181)+.26*overtone(.002,1172,.48)+.26*overtone(.043,901,.35),.34,.72)
save('ground',1.28*bump(.0,57)+.55*bump(.027,109)+.5*grit(.0,3,53)+.39*grit(.026,63,9)+.41*bump(.131,72)+.31*grit(.147,8,28),.67)
for outward in (True,False):
    t=time
    spray=filtered(13)*.44+filtered(38)*.54+filtered(83)*.27
    crest=.106 if outward else .368
    shell=np.exp(-((t-crest)*4.9)**2)
    f=-1 if outward else 1
    air=np.sin(2*np.pi*(300*t+f*260*t*t))
    swell=(spray*.52+.22*air)*shell
    after=.38*grit(crest,45,4)+.14*grit(crest,6,6)
    sound=swell+after+.94*bump(crest,68)+.39*overtone(crest,467 if outward else 622,1.3)
    for j in range(19):
        sound+=skin(crest+r.uniform(.04,.58),r.uniform(470,1680),r.uniform(-6,5),30)*.094
    save('breaker' if outward else 'undertow',sound,1.31,.87)
