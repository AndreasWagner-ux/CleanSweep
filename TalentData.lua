-- CleanSweep [Forever] - talents for leveling: what a tree is good for, in which order its points go and why.
-- grid = the tree as it stands in the game: rows from top to bottom, talents from left to right, name:ranks. The game shows its
-- own (translated) names; the grid is only used to find the talent again and to notice when Blizzard changed a tree.
-- order = 51 points from level 10 to 60. Written by hand for playing alone: staying alive comes before speed.
-- License: GPL-3.0-or-later

local ADDON, ns = ...

ns.TALENTS = {}

ns.TALENTS.WARLOCK = {
    suggest = 1,
    trees = {
        { -- Affliction
            grid = "Improved Life Tap:2,Suppression:5,Improved Corruption:5|Grim Reach:2,Soul Harvest:2,Improved Drains:3|Improved Bane of Agony:2,Fel Concentration:3,Amplify Curse:1,Pandemic:3|Malevolence:5,Nightfall:2,Curse of Exhaustion:1|Siphon Life:1,Soul Siphon:3|Shadow Mastery:5|Wrack:1",
            good = { "Easiest start. Drain Life heals you, you seldom have to drink.", "Leichtester Einstieg. Blutsauger heilt dich, du musst selten trinken." },
            bad = { "Kills slowly but steadily, no big hits.", "Tötet langsam, aber stetig, keine großen Treffer." },
            order = "Improved Corruption 5,Suppression 3,Improved Drains 3,Improved Life Tap 2,Improved Bane of Agony 2,Fel Concentration 3,Nightfall 2,Siphon Life 1,Soul Siphon 3,Malevolence 1,Shadow Mastery 5,Wrack 1,Demonic Embrace 5,Fel Vitality 3,Demonic Aegis 2,Demonic Sacrifice 1,Suppression 2,Pandemic 3,Malevolence 4",
        },
        { -- Demonology
            grid = "Improved Health Funnel:2,Improved Imp:3,Demonic Embrace:5,Unholy Power:5|Demonic Aegis:2,Improved Voidwalker:3,Fel Vitality:3,Demonic Energies:2|Improved Sayaad:3,Demonic Sacrifice:1,Master Summoner:2|Decimation:2,Fel Domination:1,Demonic Brand:3|Improved Felhunter:3,Soul Link:1,Demonic Knowledge:3|Master Demonologist:5|Demonic Pact:1",
            good = { "Your demon takes the hits. Strong from about level 27.", "Dein Dämon steckt die Treffer ein. Stark ab etwa Stufe 27." },
            bad = { "Slower until then. Hard when the demon dies.", "Bis dahin langsamer. Schwierig, wenn der Dämon stirbt." },
            order = "Unholy Power 5,Demonic Energies 2,Fel Vitality 3,Master Summoner 2,Demonic Sacrifice 1,Demonic Embrace 2,Demonic Brand 3,Fel Domination 1,Demonic Embrace 1,Soul Link 1,Demonic Knowledge 3,Demonic Embrace 1,Master Demonologist 5,Demonic Pact 1,Improved Corruption 5,Improved Life Tap 2,Suppression 3,Improved Drains 3,Fel Concentration 3,Suppression 2,Demonic Embrace 1,Demonic Aegis 1",
        },
        { -- Destruction
            grid = "Destructive Reach:2,Improved Shadow Bolt:5,Bane:5|Molten Skin:5,Cataclysm:3,Aftermath:5|Ruin:5,Shadowburn:1|Intensity:3,Agonizing Flames:3,Conflagrate:1|Pyroclasm:2,Bane of Havoc:1,Fire and Brimstone:3|Shadow and Flame:5|Incinerate:1",
            good = { "Big hits. Good in dungeons, where somebody else holds the enemies.", "Große Treffer. Gut in Dungeons, wo ein anderer die Gegner hält." },
            bad = { "Long casts and a lot of mana: you drink often.", "Lange Zauberzeiten und viel Mana: du trinkst oft." },
            order = "Bane 5,Cataclysm 3,Aftermath 2,Shadowburn 1,Aftermath 3,Ruin 1,Conflagrate 1,Ruin 4,Bane of Havoc 1,Agonizing Flames 3,Fire and Brimstone 1,Shadow and Flame 5,Incinerate 1,Improved Corruption 5,Suppression 3,Improved Drains 3,Improved Life Tap 2,Fire and Brimstone 2,Demonic Embrace 5",
        },
    },
    why = {
        ["Improved Corruption"] = { "Corruption is cast faster, at 5 of 5 at once, even while you walk.", "Verderbnis geht schneller, mit 5 von 5 sofort und auch im Laufen." },
        ["Suppression"] = { "Your spells miss less often.", "Deine Zauber gehen seltener daneben." },
        ["Improved Drains"] = { "Drain Life heals you more.", "Blutsauger heilt dich stärker." },
        ["Improved Life Tap"] = { "Life Tap gives more mana, so you drink less.", "Aderlass bringt mehr Mana, du trinkst weniger." },
        ["Improved Bane of Agony"] = { "More damage from a spell you use on every enemy.", "Mehr Schaden bei einem Zauber, den du auf jeden Gegner legst." },
        ["Fel Concentration"] = { "Hits interrupt your drains less often.", "Treffer stören deine Entzugszauber seltener." },
        ["Nightfall"] = { "Now and then a Shadow Bolt at once.", "Ab und zu ein Schattenblitz sofort." },
        ["Siphon Life"] = { "Damages the enemy and heals you all the time.", "Schadet dem Gegner und heilt dich dabei laufend." },
        ["Soul Siphon"] = { "Drains get stronger with every one of your spells on the enemy.", "Entzugszauber werden mit jedem deiner Zauber auf dem Gegner stärker." },
        ["Malevolence"] = { "More critical hits with shadow spells.", "Mehr kritische Treffer mit Schattenzaubern." },
        ["Shadow Mastery"] = { "More shadow damage.", "Mehr Schattenschaden." },
        ["Wrack"] = { "New spell: your lasting damage works faster on the enemy.", "Neuer Zauber: Dein Schaden über Zeit wirkt schneller." },
        ["Pandemic"] = { "Critical hits of your lasting damage hurt more.", "Kritische Treffer deines Schadens über Zeit sind stärker." },
        ["Demonic Embrace"] = { "More stamina, so you can take more.", "Mehr Ausdauer, du hältst mehr aus." },
        ["Fel Vitality"] = { "More health for your demon, more mana for both of you.", "Mehr Leben für den Dämon, mehr Mana für euch beide." },
        ["Demonic Aegis"] = { "Your demon armor protects you better.", "Deine Dämonenrüstung schützt dich besser." },
        ["Demonic Sacrifice"] = { "Sacrifice your demon for a bonus that lasts two hours.", "Opfere den Dämon für einen Bonus, der zwei Stunden hält." },
        ["Unholy Power"] = { "Your demon does more damage.", "Dein Dämon macht mehr Schaden." },
        ["Demonic Energies"] = { "Your damage heals your demon.", "Dein Schaden heilt deinen Dämon." },
        ["Master Summoner"] = { "Summon a new demon faster and cheaper.", "Neuen Dämon schneller und billiger beschwören." },
        ["Demonic Brand"] = { "Searing Pain gives your demon extra attacks. Now it gets fast.", "Sengender Schmerz gibt dem Dämon Zusatzangriffe. Ab jetzt geht es schnell." },
        ["Fel Domination"] = { "A new demon at once when yours has died.", "Sofort ein neuer Dämon, wenn deiner gestorben ist." },
        ["Soul Link"] = { "Your demon takes a part of the damage you get.", "Dein Dämon übernimmt einen Teil deines Schadens." },
        ["Demonic Knowledge"] = { "More spell damage as long as your demon is there.", "Mehr Zauberschaden, solange dein Dämon da ist." },
        ["Master Demonologist"] = { "A bonus for you and your demon, depending on the demon.", "Ein Bonus für dich und den Dämon, je nach Dämon." },
        ["Demonic Pact"] = { "Keep the bonus of the sacrifice with another demon.", "Behalte den Bonus der Opferung auch mit einem anderen Dämon." },
        ["Bane"] = { "Shadow Bolt and Immolate are cast faster.", "Schattenblitz und Feuerbrand gehen schneller." },
        ["Cataclysm"] = { "Destruction spells cost less mana.", "Zerstörungszauber kosten weniger Mana." },
        ["Aftermath"] = { "Immolate hits harder at the start.", "Feuerbrand trifft am Anfang stärker." },
        ["Shadowburn"] = { "New spell: finishes an enemy at once.", "Neuer Zauber: erledigt einen Gegner sofort." },
        ["Ruin"] = { "Critical hits are much stronger.", "Kritische Treffer sind viel stärker." },
        ["Conflagrate"] = { "New spell: a big hit at once on burning enemies.", "Neuer Zauber: sofort ein großer Treffer auf brennende Gegner." },
        ["Bane of Havoc"] = { "A part of your damage also hits a second enemy.", "Ein Teil deines Schadens trifft auch einen zweiten Gegner." },
        ["Agonizing Flames"] = { "More damage with all destruction spells.", "Mehr Schaden mit allen Zerstörungszaubern." },
        ["Fire and Brimstone"] = { "Conflagrate is critical more often.", "Feuersbrunst trifft öfter kritisch." },
        ["Shadow and Flame"] = { "Conflagrate and Shadowburn make your next spells stronger.", "Feuersbrunst und Schattenbrand machen deine nächsten Zauber stärker." },
        ["Incinerate"] = { "New spell: strong against burning enemies.", "Neuer Zauber: stark gegen brennende Gegner." },
    },
}
