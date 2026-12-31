cd /home/claude/hex86h/godot; rm -rf /tmp/ut/d4; XDG_DATA_HOME=/tmp/ut/d4 timeout -s KILL ${T:-150} /home/claude/gd/godot --headless --max-fps 30 --path . -s /tmp/ut/n4.gd > /tmp/ut/n4.log 2>&1
grep -v "leaked\|RID\|OK 村\|OK 話\|OK Esc\|cleanup\|^Godot\|^$" /tmp/ut/n4.log | head -${N:-70} | cut -c1-300
