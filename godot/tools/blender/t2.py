from crea import *
O='/home/claude/hex86h/godot/assets/m4'
def go(n,B,fn,an,h=.011,tr=5000,tx=512,**k):
    reset(); S=Sculpt(B,h); fn(S); finish(S,n,O,tr,tx,make_arm(B),an,**k)
go('t_wolf',beast_bones(),lambda S:beast(S),beast_anims()); go('t_bull',beast_bones(1),lambda S:beast(S,1,gaunt=.2),beast_anims(1)); go('t_horse',beast_bones(0,1),lambda S:beast(S,0,1),beast_anims(0,1))
go('t_spider',bug_bones(),lambda S:bug(S),bug_anims()); go('t_scorp',bug_bones(True),lambda S:bug(S,True,hairy=0),bug_anims(True)); go('t_bat',bat_bones(),bat,bat_anims,.009); go('t_plant',plant_bones(),plant,plant_anims); go('t_blob',blob_bones(),blob,blob_anims)
from preview import *
preview(['t_wolf','t_bull','t_horse','t_spider','t_scorp','t_bat','t_plant','t_blob'],'/home/claude/chk/p2.png',acts=(('idle',1),('attack',11)),yaw=(.7,),res=400,ortho=2.3,z=.55)
