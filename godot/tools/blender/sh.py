import sys,glob
from PIL import Image
L=[f for n in sys.argv[2].split(',') for f in sorted(glob.glob('/home/claude/film/t_%s_*.jpg'%n))]
w,h=640,272;c=int(sys.argv[3]) if len(sys.argv)>3 else 3
o=Image.new('RGB',(w*c,h*((len(L)+c-1)//c)))
for i,f in enumerate(L): o.paste(Image.open(f).resize((w,h)),(i%c*w,i//c*h))
o.save('/home/claude/chk/%s.png'%sys.argv[1])
