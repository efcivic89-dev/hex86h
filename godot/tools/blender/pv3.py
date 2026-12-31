import sys; sys.path.insert(0,"/home/claude/bl")
import preview
preview.preview(['x_longneck','x_sewn','x_smile','x_gape','x_faces'],'/home/claude/chk/x1.png',acts=(('idle',1),),yaw=(.4,),res=330,z=1.1,ortho=2.9,pitch=.2)
preview.preview(['x_bridge','x_drag'],'/home/claude/chk/x2.png',acts=(('idle',1),('walk',5),('attack',10)),yaw=(.7,),res=330,z=.5,ortho=2.4,pitch=.3)
preview.preview(['mirror','skull1','arm1','handup','shroud'],'/home/claude/chk/x3.png',acts=(('idle',1),),yaw=(.5,),res=330,z=.8,ortho=3.0,pitch=.3)
