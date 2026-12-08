from PIL import Image,ImageDraw,ImageFilter
import sys,os
LIFT={'celebrating':0.55}
def process(n):
    im=Image.open(f'render/{n}.png').convert('RGBA'); W=im.width
    # ground line = feet of the standing pose
    base=Image.open('render/default.png').getchannel('A').point(lambda a:255 if a>200 else 0).getbbox()[3]
    base=base*W/Image.open('render/default.png').width
    k=LIFT.get(n,1.0)
    out=Image.new('RGBA',(W,W))
    for rx,ry,alpha,blur in ((0.25,0.030,70,0.022),(0.17,0.014,125,0.008)):
        m=Image.new('L',(W,W)); d=ImageDraw.Draw(m)
        d.ellipse([W*(0.5-rx*k),base-W*ry,W*(0.5+rx*k),base+W*ry*0.8],fill=int(alpha*k))
        s=Image.new('RGBA',(W,W),(5,22,19,0)); s.putalpha(m.filter(ImageFilter.GaussianBlur(W*blur)))
        out=Image.alpha_composite(out,s)
    out=Image.alpha_composite(out,im)
    os.makedirs('final',exist_ok=True); out.save(f'final/{n}.png',optimize=True)
for n in sys.argv[1:]: process(n)
