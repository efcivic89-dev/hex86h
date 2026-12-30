import sys; sys.argv=[sys.argv[0]]+sys.argv[1:]
from preview import *
if __name__=='__main__':
    acts=[tuple([a.split(':')[0],int(a.split(':')[1])]) for a in sys.argv[3].split(',')]
    preview(sys.argv[2].split(','), sys.argv[1], acts=acts, res=300, yaw=(float(sys.argv[4]),))
