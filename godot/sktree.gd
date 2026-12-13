extends RefCounted
## ブラウザ版のスキルツリー（段ごとの並び）。自動生成

const ROWS := {
	"warrior": [["戦技", ["power", "whirl", "leap", "quake", "warcry"]], ["強化・防御", ["mastery", "iron", "guard", "berserk", "tough"]], ["炎とオーラ", ["aurafire", "auraheal", "flameblade", "elem"]]],
	"mage": [["炎", ["fire", "inferno", "meteor"]], ["氷と雷", ["frost", "light", "chain", "frostarmor"]], ["秘術", ["manashield", "teleport", "meditate", "elem"]], ["オーラ", ["aurafire", "auracold", "auralight"]]],
	"healer": [["聖光", ["holybolt", "smite", "sanctuary", "divine"]], ["癒し", ["heal", "bless", "mend"]], ["守り", ["mastery", "iron", "guard", "tough"]], ["オーラ", ["auraheal", "aurafire", "elem"]]],
	"archer": [["射撃", ["powershot", "multishot", "explarrow", "rain"]], ["属性矢", ["icearrow", "poisonarrow", "elem"]], ["技巧", ["eagle", "swift", "evade"]], ["オーラ", ["aurafire", "auracold"]]],
	"assassin": [["暗殺術", ["stab", "shadowstep", "fan", "venom"]], ["影の技", ["sharpen", "evasion", "shadowveil"]], ["強化", ["mastery", "tough"]]],
	"necromancer": [["死霊術", ["bonespear", "raise", "skelwar", "corpseexp"]], ["呪術", ["decay", "drain", "bonearmor", "chaos"]], ["強化", ["undeadmaster", "meditate", "elem"]]],
	"warlock": [["地獄の業火", ["w_hellbolt", "w_flamewhip", "w_infernal", "w_hellrain", "w_immolate", "w_hellmeteor", "w_apocflame"]], ["契約と悪魔", ["w_imp", "w_pactmaster", "w_bloodpact", "w_succubus", "w_hellhound", "w_soulharvest", "w_demonform", "w_lord"]], ["虚無と呪詛", ["w_voidbolt", "w_chains", "w_tentacle", "w_eye", "w_rift", "w_gravity", "w_doom", "w_voidmaster", "w_cataclysm"]]],
}
