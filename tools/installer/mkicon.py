from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math
R='/home/claude/toshkent-simulator/assets/fonts/Unbounded.ttf'
NEON=(51,224,199); GOLD=(255,191,71); INK=(9,11,26)
def icon(S=1024):
    im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    r=int(S*0.2)
    # background squircle gradient
    bg=Image.new('RGBA',(S,S)); bd=ImageDraw.Draw(bg)
    for y in range(S):
        t=y/S; c=(int(12+20*t),int(20+40*t),int(48+40*t),255); bd.line([(0,y),(S,y)],fill=c)
    mask=Image.new('L',(S,S),0); ImageDraw.Draw(mask).rounded_rectangle([0,0,S-1,S-1],r,fill=255)
    im.paste(bg,(0,0),mask)
    # sun glow
    glow=Image.new('RGBA',(S,S),(0,0,0,0)); gd=ImageDraw.Draw(glow)
    gd.ellipse([S*0.52,S*0.18,S*0.92,S*0.58],fill=GOLD+(200,))
    glow=glow.filter(ImageFilter.GaussianBlur(S*0.05)); im.alpha_composite(Image.composite(glow,Image.new('RGBA',(S,S)),mask))
    d=ImageDraw.Draw(im)
    d.ellipse([S*0.6,S*0.26,S*0.84,S*0.5],fill=GOLD+(255,))
    # skyline
    sil=(6,8,20,255)
    import random; random.seed(3)
    x=0
    while x<S:
        w=random.randint(int(S*0.06),int(S*0.12)); h=random.randint(int(S*0.12),int(S*0.26))
        d.rectangle([x,S*0.74-h,x+w,S],fill=sil); x+=w+random.randint(2,int(S*0.02))
    tx=S*0.3
    d.rectangle([tx-S*0.012,S*0.14,tx+S*0.012,S*0.8],fill=sil)
    d.rectangle([tx-S*0.045,S*0.33,tx+S*0.045,S*0.37],fill=sil)
    d.rectangle([tx-S*0.03,S*0.3,tx+S*0.03,S*0.33],fill=sil)
    d.polygon([(tx-S*0.12,S*0.8),(tx-S*0.015,S*0.45),(tx+S*0.015,S*0.45),(tx+S*0.12,S*0.8)],fill=sil)
    d.pieslice([S*0.62,S*0.6,S*0.9,S*0.88],180,360,fill=sil)
    # ikat band
    by=int(S*0.8); bh=int(S*0.05)
    d.rectangle([0,by,S,by+bh],fill=(20,24,50,255))
    n=10
    for i in range(n+1):
        cx=i*S/n; col=NEON if i%2 else GOLD
        d.polygon([(cx,by-2),(cx+S/(2*n),by+bh/2),(cx,by+bh+2),(cx-S/(2*n),by+bh/2)],fill=col+(255,))
        d.polygon([(cx,by+bh*0.25),(cx+S/(5*n),by+bh/2),(cx,by+bh*0.75),(cx-S/(5*n),by+bh/2)],fill=(20,24,50,255))
    # TS letters
    f=ImageFont.truetype(R,int(S*0.36)); f.set_variation_by_axes([800])
    txt='TS'; bb=d.textbbox((0,0),txt,font=f); w=bb[2]-bb[0]
    pos=(S/2-w/2-bb[0],S*0.42-bb[1])
    sh=Image.new('RGBA',(S,S),(0,0,0,0)); ImageDraw.Draw(sh).text((pos[0],pos[1]+S*0.02),txt,font=f,fill=(0,0,0,180))
    im.alpha_composite(Image.composite(sh.filter(ImageFilter.GaussianBlur(S*0.01)),Image.new('RGBA',(S,S)),mask))
    d=ImageDraw.Draw(im); d.text(pos,txt,font=f,fill=(255,255,255,255),stroke_width=int(S*0.012),stroke_fill=NEON+(255,))
    # bottom fill below band
    d2=Image.new('RGBA',(S,S),(0,0,0,0)); ImageDraw.Draw(d2).rectangle([0,by+bh,S,S],fill=sil)
    im.alpha_composite(Image.composite(d2,Image.new('RGBA',(S,S)),mask))
    # border
    ImageDraw.Draw(im).rounded_rectangle([S*0.01,S*0.01,S*0.99,S*0.99],r,outline=NEON+(160,),width=int(S*0.012))
    return im
big=icon(1024)
big.save('/home/claude/work/inst/icon_1024.png')
big.resize((256,256),Image.LANCZOS).save('/home/claude/toshkent-simulator/assets/app_icon.png')
big.save('/home/claude/toshkent-simulator/assets/app_icon.ico',sizes=[(256,256),(128,128),(64,64),(48,48),(32,32),(24,24),(16,16)])
# installer bitmaps
def side():
    W,H=164,314; im=Image.new('RGB',(W,H)); d=ImageDraw.Draw(im)
    for y in range(H):
        t=y/H; d.line([(0,y),(W,y)],fill=(int(10+20*t),int(16+30*t),int(40+30*t)))
    ic=big.resize((120,120),Image.LANCZOS); im.paste(ic,(22,40),ic)
    f=ImageFont.truetype(R,17); f.set_variation_by_axes([700])
    d.text((W/2,190),'TOSHKENT',font=f,fill=(255,255,255),anchor='mm')
    f2=ImageFont.truetype(R,11); f2.set_variation_by_axes([500])
    d.text((W/2,212),'S I M U L A T O R',font=f2,fill=GOLD,anchor='mm')
    for i in range(12):
        cx=i*W/11; col=NEON if i%2 else GOLD
        d.polygon([(cx,286),(cx+7,294),(cx,302),(cx-7,294)],fill=col)
    im.save('/home/claude/work/inst/side.bmp')
def header():
    W,H=150,57; im=Image.new('RGB',(W,H),(255,255,255)); ic=big.resize((50,50),Image.LANCZOS); im.paste(ic,(W-54,3),ic); im.save('/home/claude/work/inst/header.bmp')
side(); header()
print('ok')
