cd /home/claude/hex86h/godot
python3 /tmp/ut/rtdb.py & SP=$!
sleep 1
for r in a b; do (rm -rf /tmp/ut/dw$r; FSDB=http://127.0.0.1:8099 ROLE=$r XDG_DATA_HOME=/tmp/ut/dw$r timeout -s KILL 200 /home/claude/gd/godot --headless --max-fps 30 --path . -s /tmp/ut/wu.gd > /tmp/ut/wu$r.log 2>&1) & P="$P $!"; done
wait $P; kill $SP
for r in a b; do grep "^\[\|SCRIPT ERR\|Parse Err\|   at:" /tmp/ut/wu$r.log | grep -v "cleanup\|clear (" | cut -c1-900 | head -40; done
