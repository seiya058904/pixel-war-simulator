"""Offline source for the game's parametric percussion, impacts and surf."""
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets"
R = 32000
rng = np.random.default_rng(28072)
def clock(seconds):
    global t
    t = np.arange(round(R * seconds)) / R

def sine(freq, glide=0):
    return np.sin(2*np.pi*(freq*t + glide*(1-np.exp(-t*18))/18))

def wind(width=1):
    n = rng.normal(size=t.shape)
    return np.convolve(n,np.ones(width),'same') / np.sqrt(width)

def bell(pitch, decay):
    return sum(sine(pitch*r)*weight*np.exp(-t*decay*(1+r*.3))
               for r,weight in [(1,1),(1.006,.35),(2.75,.5),(4.56,.29),(5.44,.3),(7.563,.14)])

def write(name, x, gain=.72):
    x = x*gain/np.max(np.abs(x))
    x *= np.minimum(1,t*1200)*np.clip((t[-1]-t)*30,0,1)
    with wave.open(str(OUT / (name+".wav")), "wb") as f:
        f.setparams((1,2,R,len(t),'NONE','not compressed'))
        f.writeframes((x*32760).astype('<i2').tobytes())

def knock(at,frequency,fall,weight=1):
    n=np.maximum(0,t-at)
    return (np.sin(2*np.pi*(frequency*n+7*(1-np.exp(-n*31))))+
            .24*wind(15))*np.exp(-n*fall)*(t>=at)*weight

clock(.72)
write('anchor',knock(0,192,16)+.45*bell(718,6)+
      .28*sum(np.roll(bell(1190+85*i,22),round(i*.055*R)) for i in range(4)))
write('foot',knock(0,82,13)+knock(.086,95,16,.73)+wind(31)*np.exp(-t*10)*.24)
write('dart',wind(2)*np.exp(-((t-.087)*21)**2)+.4*sine(140,671)*np.exp(-((t-.125)*15)**2))
write('shards',(bell(1260,6)*.6+np.roll(bell(1380,10),2200)*.3+
      wind(3)*.7*np.exp(-t*4))*np.minimum(t*33,1),.58)
write('skid',wind(20)*np.exp(-t*6)*(.44+.13*sine(27))+
      .28*wind(4)*np.exp(-t*12)+knock(.02,105,22))
write('wicks',wind(2)*(.3+.18*sine(38)+.2*sine(24))*np.minimum(t*3,1)*np.clip((.56-t)*16,0,1))
clock(1.4)
write('wall',knock(.0,63,6)+knock(.13,44,6,.52)+.23*wind(66)*np.exp(-t*4)+
      .18*wind(5)*np.exp(-t*18)+.29*bell(355,9))
write('roll',knock(0,121,10)+knock(.11,111,12,.6)+knock(.29,81,8,.86))
clock(10)
write('ranks',sum(knock(i*.17+rng.uniform(-.06,.06)+.1,rng.uniform(60,135),rng.uniform(9,25),
      rng.uniform(.32,.84)) for i in range(57))+.09*wind(56),.46)
clock(13)
write('chime',sum(np.roll(bell(freq,rng.uniform(1,1.9)),int(at*R)) for freq,at in
      [(784,.1),(1174,1.38),(987,1.7),(660,6.5),(987,8.1),(1320,8.57)])+wind(183)*.135,.35)
