from pathlib import Path
from struct import unpack

def lum(rgb):
    s = [v/255 for v in bytes.fromhex(rgb)]
    return sum(c*(v/12.92 if v<=0.04045 else ((v+0.055)/1.055)**2.4) for v,c in zip(s,[.2126,.7152,.0722]))
def contrast(a,b):
    x,y = sorted([lum(a),lum(b)])
    return (y+.05)/(x+.05)
for fg,bg in [
    ('1a1b20 5d626d 174fc8 b92826 087045 8c5100','fdfcf9 f0f0f2'),
    ('f6f6f8 b5bac6 94baff ff827c 79e4ac ffc36e','101115 22242b'),
    ('174fc8','e9e9eb'),('94baff','46474e'),('b92826','ffdad3'),('ff827c','50272a')
]:
    for a in fg.split():
        for b in bg.split():
            print(a,b,round(contrast(a,b),2))
