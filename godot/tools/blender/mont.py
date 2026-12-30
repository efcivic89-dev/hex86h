import cv2,sys,numpy as np
o=sys.argv[1]; a=[cv2.resize(cv2.imread(f'/home/claude/chk/{n}.png'),(800,450),interpolation=cv2.INTER_AREA) for n in sys.argv[2:]]
while len(a)%2: a.append(a[0]*0)
cv2.imwrite(o,np.vstack([np.hstack(a[i:i+2]) for i in range(0,len(a),2)]),[1,88])
