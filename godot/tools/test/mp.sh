cd /home/claude/hex86h/godot
python3 /tmp/ut/rtdb.py & SP=$!
sleep 1
for r in h g k; do (rm -rf /tmp/ut/dm$r; FSDB=http://127.0.0.1:8099 ROLE=$r XDG_DATA_HOME=/tmp/ut/dm$r timeout -s KILL 120 /home/claude/gd/godot --headless --max-fps 30 --path . -s /tmp/ut/mp.gd > /tmp/ut/mp$r.log 2>&1) & P="$P $!"; done
wait $P; curl -s --noproxy 127.0.0.1 http://127.0.0.1:8099/_stat.json; echo; curl -s --noproxy 127.0.0.1 http://127.0.0.1:8099/.json | cut -c1-300; echo; kill $SP
for r in h g k; do grep "^\[\|SCRIPT ERR\|Parse Err\|   at:" /tmp/ut/mp$r.log | grep -v "cleanup\|clear (" | cut -c1-260 | head -50; done
