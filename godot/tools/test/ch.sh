cd /home/claude/hex86h/godot
python3 /tmp/ut/rtdb.py & SP=$!
sleep 1
for r in a b; do (rm -rf /tmp/ut/dc$r; FSDB=http://127.0.0.1:8099 ROLE=$r XDG_DATA_HOME=/tmp/ut/dc$r timeout -s KILL 150 /home/claude/gd/godot --headless --max-fps 30 --path . -s /tmp/ut/ch.gd > /tmp/ut/ch$r.log 2>&1) & P="$P $!"; done
wait $P; kill $SP
for r in a b; do grep "^\[\|SCRIPT ERR\|Parse Err\|   at:" /tmp/ut/ch$r.log | grep -v "cleanup\|clear (" | cut -c1-900 | head -20; done
