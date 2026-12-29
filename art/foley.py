"""Offline source for the game's parametric percussion, impacts and surf."""
from pathlib import Path
import wave
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets"
R = 32000
rng = np.random.default_rng(3141)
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

clock(.3)
write("click", bell(710,21)+.2*wind(8)*np.exp(-t*140),.48)
write("place", sine(171,250)*np.exp(-t*28)+bell(925,38)*.24+wind(10)*np.exp(-t*95))
write("slash", (wind(4)-.3*wind(2))*np.exp(-((t-.035)*27)**2)+
       (bell(1150,14)+sine(128,330))*np.exp(-t*10)+wind(21)*np.exp(-t*45))
write("shoot", wind(2)*np.exp(-((t-.055)*23)**2)+sine(375,340)*np.exp(-t*45),.54)
clock(.6)
write("block",bell(833,5.1)+.72*bell(970,6.2)+wind(3)*np.exp(-t*40))
write("bolt", 2*(np.sign(sine(125,910))*.39+wind(6))*np.exp(-t*8)*(1.+.6*sine(23))+
      sine(86,150)*np.exp(-t*6))
write("heal",bell(580,5.4)+bell(870,4.1)*np.minimum(t*8,1))
clock(1.6)
write("drum", 2*sine(54,131)*np.exp(-t*5)+sine(97,62)*np.exp(-7*t)+wind(9)*np.exp(-t*30)+wind(93)*np.exp(-6*t)*.41)
write("blast", 1.5*sine(46,150)*np.exp(-t*6)+wind(8)*np.exp(-t*13)+wind(80)*np.exp(-t*3.6)+wind(20)*np.exp(-((t-.21)*22)**2))
clock(3.5)
write("ring", 2*bell(196,1.15)+bell(392,1.3)+sine(59,33)*np.exp(-t*5)+wind(40)*np.exp(-t*21))
write("win", sum(np.roll(bell(p,2.7),int(o*R)) for p,o in [(392,0),(587,.13),(784,.28),(987,.55),(1174,.6)])+sine(65,120)*np.exp(-t*6))
clock(13.0)
write("sea", (.3*wind(12)+.2*wind(4)+.9*wind(171))*(.48+.24*sine(2/13.)+.12*sine(3/13.)),.34)
