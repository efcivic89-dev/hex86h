# 連番の静止画 → なめらかな動画（24コマ）。Godotが読めるOgg Theora
O=/home/claude/hex86h/godot/assets/film; mkdir -p $O; F=/home/claude/film
V="crop=704:288,minterpolate=fps=24:mi_mode=mci:mc_mode=aobmc:vsbmc=1,eq=gamma=1.32:contrast=1.06:saturation=1.12,noise=alls=4:allf=t,vignette=PI/6"
enc() { o=$1; shift; : > /tmp/fl.txt; for s in "$@"; do ffmpeg -v error -y -framerate 8 -i $F/$s/%04d.jpg -vf "tpad=stop_mode=clone:stop_duration=0.3,$V" -t $(python3 -c "import glob;print(len(glob.glob('$F/$s/*.jpg'))/8)") -c:v ffv1 /tmp/$s.mkv; echo "file '/tmp/$s.mkv'" >> /tmp/fl.txt; done; ffmpeg -v error -y -f concat -safe 0 -i /tmp/fl.txt -c:v libtheora -q:v ${Q:-8} -g 48 -an $O/$o.ogv; ls -la $O/$o.ogv; }
if [ -n "$1" ]; then enc "$@"; exit; fi
enc op op1 op2 op3 op4 op5 op6; for a in 2 3 4 5 6; do enc act$a act$a; done; enc end end1 end2
