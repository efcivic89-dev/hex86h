import sys; sys.path.insert(0,'/home/claude/bl')
from hum import *
O='/home/claude/hex86h/godot/assets/m4'
def zombie():
    reset(); B=bones(); S=Sculpt(B,.011); body(S,'rot',gaunt=.65,musc=.2); rotface(S,'rot',jaw=.7,hair=9); rags(S,'cloth',.45,.19,.3); 
    A=make_arm(B); finish(S,'zombie',O,5000,512,A,anims('zombie','',.35,.75),blood=.6)
def skeleton():
    reset(); B=bones(); S=Sculpt(B,.010); weapon(S,'sword',mat='rust'); body(S,'bone',gaunt=1.0,musc=0,thick=.72,d=wrinkle(.002,30)); skull(S); rags(S,'cloth',.5,.17,.35,3)
    A=make_arm(B); finish(S,'skeleton',O,5000,512,A,anims('normal','one',.15),blood=.1)
def knight():
    reset(); B=bones(extra=(cape_bones,)); S=Sculpt(B,.011); weapon(S,'great'); body(S,'iron',musc=0); plate(S,'iron',1.08,spikes=2,pauld=1.15,skull_=True); helm(S,'great','iron',1.0,horns=1); cape(S)
    A=make_arm(B); finish(S,'knight',O,8000,1024,A,anims('hero','two',.05),blood=.4)
for n in sys.argv[1:]: globals()[n]()
