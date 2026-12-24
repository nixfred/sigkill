#include "Story.h"

// Compiled snapshot of the authored resources at b7d4e2e. Commands are display text only.
namespace sk {
const List<Weapon>& arsenal() {
    static const List<Weapon> rows = {
        {"terminal_cannon", "Terminal cannon", 0.16, 120, 25, 1, 0, -1, -1, 0},
        {"sigterm", "SIGTERM", 0.9, 40, 14, 9, 6, 6, 24, 2.2},
        {"sigkill_rail", "SIGKILL rail rifle", 1, 120, 1000, 1, 0, -1, -1, 0},
        {"fork_bomb", "Fork bomb", 0.6, 30, 22, 1, 0, 2, 0, 0.5},
        {"fork_shotgun", "fork() shotgun", 1.2, 30, 12, 6, 5, 4, 16, 2.6},
        {"grep_seeker", "grep seeker", 0.7, 45, 18, 1, 6, 6, 24, 2},
        {"rm_rf_cannon", "rm -rf cannon", 2.5, 45, 140, 1, 0, 1, 3, 3.2},
        {"cron_mines", "cron mines", 0.5, 4, 55, 1, 0, 3, 6, 2.4},
        {"ping_sonar", "ping", 7, 18, 0, 1, 0, -1, -1, 0},
        {"chmod_000", "chmod 000", 0.1, 22, 0, 1, 0, -1, -1, 0},
        {"pipe_chain", "pipe |", 0.45, 30, 26, 1, 0, -1, -1, 0},
        {"dev_null", "/dev/null", 1, 30, 0, 1, 0, 2, 0, 0.5},
        {"sighup", "SIGHUP", 0.8, 30, 0, 1, 0, 2, 0, 0.5}
    };
    return rows;
}

static Mission login() {
    return {
        "login", "login", "Survive your first timeslices on the scheduler's floor, then follow the spawn trail down to where they come from.", "tron", {"terminal_cannon", "sigterm"}, {},
    {
        {"floor", "survive", "Hold the floor for one timeslice", "1 cannon never runs dry. 2 SIGTERM: get close", "", "", "", "", {}, {}, {"sigkill_rail"}, {}, 1, 40, 2},
        {"trail", "reach", "Follow the spawn trail", "the vents leak green where they climb out", "plaza", "", "", "", {}, {}, {}, {}, 1, 0, 3.5},
        {"pack", "kill", "Hold the plaza against the pack", "kills fill the rail's meter: 3 once it's lit", "", "", "", "", {"pack_a", "pack_b", "lead", "escort"}, {}, {}, {}, 10, 0, 2},
        {"temporary", "log", "Read the terminal log", "walk through a terminal to read it", "", "temporary", "", "", {}, {}, {}, {}, 1, 0, 2},
        {"gate", "reach", "Follow the spawn trail to the vent", "", "gate", "", "", "", {}, {}, {}, {}, 1, 0, 3},
        {"surge", "survive", "Hold the vent while it opens", "{reload} reloads", "", "", "", "", {}, {}, {}, {}, 1, 30, 2},
        {"drop", "reach", "Drop into the vent", "", "below", "", "", "", {}, {}, {}, {}, 1, 0, 7}
    },
    {
        {"temporary", "migrate.sh", "log_1", "#!/bin/sh\n# temporary. remove after the migration.\nexec ./watchdog --respawn --forever"},
        {"sched", "sched.log", "log_3", "tick 8813904  grant 10ms  rogue.d\ntick 8813905  grant 10ms  rogue.d\ntick 8813906  grant 10ms  rogue.d\n47 processes this tick. none of them started by a session."},
        {"watchdog", "watchdog.conf", "log_2", "# restart whatever stops. TODO: say what to watch.\nwatch =\nrestart = always\nmax_restarts = unlimited\nnotify = nobody"}
    },
    {
        {"start", "auditor", "audit: user=? action=enter path=/scheduler result=DENIED reason=\"no session\"", 0},
        {"begin:floor", "ai", "Arena's quiet. That's not a compliment. Quiet is when they're planning.", 0},
        {"wave:first", "ai", "Rogue's rearing. Back up or it opens you.", 0},
        {"done:floor", "ai", "That's the rail you forged on the way in. Fill the meter and it fires.", 0},
        {"begin:trail", "ai", "See the vents? They're leaking. Whatever's under this floor is spawning them.", 0},
        {"wave:pack_a", "ai", "That's a pack. Keep moving. Standing still is how they flank.", 0},
        {"wave:lead", "ai", "That one's running at the highest priority. Bigger. Same answer.", 0},
        {"done:pack", "ai", "Nice shot. I'd tell you your accuracy, but you'd stop trusting me.", 0},
        {"begin:temporary", "auditor", "audit: user=? action=read path=/scheduler/logs result=DENIED reason=\"no session\"", 0},
        {"log:temporary", "ai", "Found a log. Your handwriting. Well. Your comment style.", 0},
        {"log:sched", "ai", "Every tick it hands them time. Nobody asked it to. Nobody told it not to.", 0},
        {"log:watchdog", "ai", "A watchdog with nothing to watch. So it watches whatever moves. Us.", 0},
        {"begin:gate", "auditor", "audit: user=? action=follow path=/scheduler/spawn result=DENIED reason=\"no session\"", 0},
        {"done:gate", "ai", "White ICE. Policy, made solid. We're not getting through that today.", 0},
        {"begin:surge", "ai", "The vent's opening. Something's coming up first.", 0},
        {"done:surge", "auditor", "audit: path=/scheduler/spawn status=BREACHED. floor reallocated.", 0},
        {"begin:drop", "ai", "Floor's giving. Down's where they come from. So, down.", 0},
        {"complete", "ai", "Well. That's not in the arena brochure.", 0},
        {"fail", "ai", "Up. Again. It's one timeslice.", 0}
    },
    {
        {"done:surge", "cyberpunk", 0}
    },
    {
        {"first", "rogue", "at:4", "", "", "", "", "", {"east", "west"}, 2, 0, 0, 75, 9999, 1.2, 0},
        {"second", "rogue", "at:16", "", "", "", "", "", {"trail", "west"}, 2, 0, 0, 75, 9999, 1.5, 0},
        {"third", "rogue", "at:28", "", "", "", "", "", {"east", "trail"}, 2, 0, 0, 75, 9999, 1, 0},
        {"ambush", "rogue", "begin:trail", "", "", "", "", "", {"plaza_w"}, 1, 0, 0, 75, 9999, 0, 0},
        {"pack_a", "rogue", "begin:pack", "", "", "", "", "", {"plaza_n", "plaza_e", "plaza_w"}, 3, 0, 0, 75, 9999, 0.8, 0},
        {"pack_b", "rogue", "", "pack_a", "", "", "", "", {"plaza_e", "plaza_n", "plaza_w"}, 4, 1, 0, 75, 9999, 0.9, 0},
        {"lead", "rogue", "", "pack_b", "", "", "", "", {"plaza_n"}, 1, 1, 1, 220, 9999, 0, 0},
        {"escort", "rogue", "", "pack_b", "", "", "", "", {"plaza_e", "plaza_w"}, 2, 1, 0, 75, 9999, 1.4, 0},
        {"stray", "rogue", "begin:temporary", "", "", "", "", "", {"mid_w"}, 3, 0, 0, 75, 9999, 2, 0},
        {"guard", "rogue", "begin:gate", "", "", "", "", "", {"near_exit", "far"}, 3, 0, 0, 75, 9999, 1.5, 0},
        {"surge", "rogue", "begin:surge", "", "", "", "", "", {"near_exit", "far"}, 3, 0, 0, 75, 9999, 1.6, 0},
        {"surge_b", "rogue", "", "surge", "", "", "", "", {"far", "near_exit"}, 3, 1, 0, 75, 9999, 1.4, 0},
        {"surge_c", "rogue", "", "surge_b", "", "", "", "", {"near_exit", "far"}, 3, 1, 0, 75, 9999, 1.2, 0}
    },
    {"scheduler_breach", "the scheduler's breach", 23606, 24, 18, 14, {"INIT SYSTEMS", "CRONWORKS", "LOOPBACK", "SWAPCO", "PAGE CACHE", "SEGFAULT", "INODE HOTEL", "OVERCOMMIT", "SIGPIPE"}, {"migrate_tmp", "old_site_v2", "backup.2019", "untitled folder", "build-old", "do_not_delete", "final_FINAL", "notes.bak", "scratch", "spool"}},
    4.5
    };
}

static Mission defunct() {
    return {
        "defunct", "defunct", "Find where the zombies come from and kill their parent, so init can adopt and reap them all.", "cyberpunk", {"terminal_cannon", "sigterm", "sigkill_rail"}, {},
    {
        {"rain", "kill", "Find them in the rain", "9 ping: everything it reaches answers", "", "", "", "", {"rain_a", "rain_b", "rain_c"}, {"ping_sonar"}, {}, {}, 6, 0, 2},
        {"trail", "reach", "Follow them to where they queued", "the marker points where they queued", "plaza", "", "", "", {}, {}, {}, {}, 1, 0, 5.5},
        {"queue", "kill", "Clear the queue at the dead storefront", "4 fork bomb: crowds  5 fork(): up close", "", "", "", "", {"queue"}, {"fork_bomb", "fork_shotgun"}, {}, {}, 10, 0, 2},
        {"shop", "log", "Read the storefront's log", "walk through a terminal to read it", "", "storefront", "", "", {}, {}, {}, {}, 1, 0, 2},
        {"threads", "reach", "Follow their threads to their parent", "ping lights their threads", "daemon_3", "", "", "", {}, {}, {}, {}, 1, 0, 6},
        {"guard", "kill", "Kill the parent's guard", "it's guarding something sealed", "", "", "", "", {"guard"}, {}, {}, {}, 1, 0, 2},
        {"parent", "kill", "Kill their parent", "the core shows when it opens", "", "", "", "", {"nest"}, {}, {}, {}, 1, 0, 2}
    },
    {
        {"storefront", "storefront.log", "shop", "the shop closed six years ago.\nthe lights are on a timer nobody owns."},
        {"kiosk", "kiosk.log", "log_2", "HELLO AGAIN, CUSTOMER.\nyour session expired 2190 days ago.\nplease wait to be served.\nplease wait to be served."},
        {"jobs", "jobs.txt", "log_3", "STAT  PPID  COMMAND\nZ     4087  [sync] <defunct>\nZ     4087  [thumbs] <defunct>\nZ     4087  [backup] <defunct>\nparent 4087: sleeping. SIGCHLD ignored. never waits."}
    },
    {
        {"start", "auditor", "audit: user=? action=enter path=/dev/pts result=DENIED reason=\"no session\"", 0},
        {"begin:rain", "ai", "Those shapes in the rain aren't cover. Ping them. Everything it reaches answers, even the dead.", 0},
        {"woke:rain_a", "ai", "Zombies. Dead, never reaped. Nobody told them.", 0},
        {"done:rain", "ai", "See the threads? Every one of them runs somewhere. And they all run the same way.", 0},
        {"begin:trail", "auditor", "audit: user=? action=follow path=/dev/pts/4 result=DENIED reason=\"no session\"", 0},
        {"woke:queue", "ai", "That's a queue. Jobs waiting at a door that closed. Crowd: throw something that multiplies.", 0},
        {"done:queue", "ai", "They were in line for a terminal that never opened again.", 0},
        {"begin:shop", "auditor", "audit: user=? action=read path=/dev/pts/4 result=DENIED reason=\"no session\"", 0},
        {"log:storefront", "ai", "These were jobs from a terminal you closed. You said you'd check on them tomorrow.", 0},
        {"log:kiosk", "ai", "Six years of greeting nobody. Still polite about it.", 0},
        {"log:jobs", "ai", "Every one of them, the same parent. And it's not even dead. It just never asks.", 0},
        {"begin:threads", "ai", "Their threads all run down the street. Something down there started them and never came back.", 0},
        {"woke:strays", "ai", "More of them. Same threads.", 0},
        {"begin:guard", "auditor", "audit: pid 4087 state=S children=Z. SIGCHLD ignored.", 0},
        {"woke:guard", "ai", "That one's no zombie. Highest priority, standing guard over something big.", 0},
        {"wave:fork_a", "ai", "It's forking. More children. It doesn't even wait for them.", 0},
        {"done:guard", "ai", "Its guard's down. It's opening. Hit the core.", 0},
        {"done:parent", "auditor", "audit: pid 4087 exited. its children re-parented to init (pid 1). reaped.", 0},
        {"complete", "ai", "It's you. Not 'like you'. You.", 0},
        {"fail", "ai", "Up. They waited six years. They can wait one more try.", 0}
    },
    {

    },
    {
        {"rain_a", "zombie", "start", "", "at:120", "", "", "", {"rain_1", "rain_2"}, 2, 0, 0, 100, 9999, 0.1, 0},
        {"rain_b", "zombie", "start", "", "at:150", "", "", "", {"rain_3", "rain_4"}, 2, 0, 0, 100, 9999, 0.1, 0},
        {"rain_c", "zombie", "start", "", "at:180", "", "", "", {"rain_5", "rain_6"}, 2, 0, 0, 100, 9999, 0.1, 0},
        {"queue", "zombie", "start", "", "begin:queue", "", "", "", {"line"}, 10, 0, 0, 70, 9999, 0.1, 0},
        {"strays", "zombie", "start", "", "begin:threads", "", "", "", {"stray_1", "stray_2", "stray_3"}, 3, 0, 0, 100, 9999, 0.1, 0},
        {"guard", "rogue", "start", "", "begin:guard", "", "", "", {"post"}, 1, 0, 1, 260, 9999, 0, 0},
        {"nest", "parent", "start", "", "", "", "done:guard", "<parent> 4087", {"nest"}, 1, 0, 0, 750, 150, 0, 0},
        {"fork_a", "zombie", "begin:guard", "", "", "", "", "", {"fork_1", "fork_3"}, 2, 0, 0, 75, 9999, 2, 0},
        {"fork_c", "zombie", "begin:parent", "", "", "", "", "", {"fork_2", "fork_4"}, 2, 0, 0, 75, 9999, 2, 0},
        {"fork_d", "zombie", "", "fork_c", "", "", "", "", {"fork_3", "fork_1"}, 2, 0, 0, 75, 9999, 2, 0}
    },
    {"tty_row", "the closed terminals", 41201, 30, 22, 22, {"TTY ROW", "FG + BG", "SIGCHLD", "WAIT4 INC", "REAPCO", "LAST LOGIN", "DETACHED", "OPEN 24H", "BAUD MART"}, {"bg_jobs", "spool.old", "sessions", "thumbs_tmp", "exports_2019", "sync_mirror", "at_queue", "logs.1", "pts_cache"}},
    5
    };
}

static Mission while_true() {
    return {
        "while_true", "while true", "Cut a runaway loop off at its cores before it fills the cache.", "matrix", {"terminal_cannon", "sigterm", "sigkill_rail", "ping_sonar", "fork_bomb", "fork_shotgun"}, {"code_rain_vision"},
    {
        {"hot", "kill", "Find what's running hot", "6 grep: aim to mark, then fire: it seeks", "", "", "", "", {"hot"}, {"grep_seeker"}, {}, {}, 4, 0, 2},
        {"lines", "reach", "Follow the heat to the cache lines", "written walls are solid; the rest are not", "field_edge", "", "", "", {}, {}, {}, {}, 1, 0, 5},
        {"storm", "kill", "Break the fork storm", "Shift+2 pipe |: one shot runs down a line", "", "", "", "", {"storm"}, {"pipe_chain"}, {}, {}, 8, 0, 2},
        {"signed", "log", "Read what the loop left you", "in the middle of the lines", "", "signed", "", "", {}, {}, {}, {}, 1, 0, 2},
        {"cores", "kill", "Cut the loop at its cores", "{code_rain_vision}: see cores through walls", "", "", "", "", {"cores"}, {}, {}, {"code_rain_vision"}, 4, 0, 2}
    },
    {
        {"signed", "motd", "field", "it was your loop. i only let it run. ~"},
        {"swap", "swap.log", "log_2", "page 0x7f3a evicted.\npage 0x7f3a requested.\npage 0x7f3a evicted.\npage 0x7f3a requested.\npage 0x7f3a evicted."},
        {"tmp", "README", "log_1", "this directory is cleared at every reboot.\nlast reboot: never."}
    },
    {
        {"start", "auditor", "audit: user=? action=enter path=/var/cache result=DENIED reason=\"no session\"", 0},
        {"begin:hot", "ai", "Runaways. Loops with no exit, running hot. Don't chase them: mark them. grep finds its match.", 0},
        {"begin:lines", "ai", "Rain's getting greener this way. Whatever lives here doesn't get written to disk.", 0},
        {"begin:lines", "auditor", "audit: user=? action=read path=/var/cache/lines result=DENIED reason=\"no session\"", 0},
        {"begin:storm", "ai", "It's forking. A whole storm of them, in a line. Pipe them: one shot runs down the chain.", 0},
        {"done:storm", "ai", "Something in the middle of the lines. A file. It wasn't there before.", 0},
        {"log:signed", "ai", "It signed it. Of course it signed it.", 3},
        {"begin:cores", "auditor", "audit: pid 2271 (while true) running on cpu0-cpu3. cache filling.", 0},
        {"begin:cores", "ai", "Four cores, one loop. Walls mid-rewrite aren't solid: look through them, shoot through them.", 4},
        {"cache:50", "ai", "Cache is half full. When it fills, the machine kills whatever's biggest. That's us.", 0},
        {"cache:75", "ai", "Three quarters. Faster would be good.", 0},
        {"log:swap", "ai", "Evicted, requested, evicted. It's a loop too. Everything in here is.", 0},
        {"log:tmp", "ai", "'Last reboot: never.' That explains a lot.", 0},
        {"done:cores", "auditor", "audit: pid 2271 (while true) interrupted. exit 130. cache flushed.", 2.6},
        {"complete", "ai", "...Tell me you saw that too.", 2.2},
        {"fail", "ai", "It never stops on its own. That's the whole point of it. Again.", 0}
    },
    {

    },
    {
        {"hot", "swarm", "start", "", "", "", "", "", {"hot_1", "hot_2", "hot_3", "hot_4"}, 4, 0, 0, 50, 9999, 0.4, 0},
        {"storm", "swarm", "begin:storm", "", "", "", "", "", {"core_a", "core_b", "core_c", "core_d"}, 8, 0, 0, 25, 9999, 0.25, 0},
        {"cores", "core", "begin:cores", "", "", "", "", "cpu{n}", {"core_a", "core_b", "core_c", "core_d"}, 4, 0, 0, 500, 100, 0.5, 0},
        {"kids", "swarm", "", "", "", "", "", "", {}, 12, 0, 0, 25, 9999, 0, 0}
    },
    {"cache_lines", "the cache lines", 270413, 32, 26, 18, {"PAGE CACHE", "TMPFS", "VOLATILE", "NO PERSIST", "L2 MISS", "WRITE BACK", "EVICTED", "HOT PATH", "SWAPPED OUT"}, {"tmp", "page_cache", "swap.0", "shm", "run", "loop.out", "core.2271", "dirty_pages", "evict.q"}},
    6.5
    };
}

static Mission permission_denied() {
    return {
        "permission_denied", "permission denied", "Break into the machine's own records and learn who owns the daemons.", "tron", {"terminal_cannon", "sigterm", "sigkill_rail", "ping_sonar", "fork_bomb", "fork_shotgun", "grep_seeker", "pipe_chain"}, {"breakers"},
    {
        {"rule1", "kill", "Break the first deny rule", "Y loads a breaker, U runs it: brute, up close", "", "", "", "", {"wall_1"}, {}, {}, {"breakers"}, 1, 0, 2},
        {"enforce", "kill", "Break the enforcement nodes", "their domes jam your hand and scramble the HUD", "", "", "", "", {"nodes_1"}, {}, {}, {}, 2, 0, 2},
        {"rule2", "kill", "Break the second deny rule", "brute's on the floor ahead; the cannon works", "", "", "", "", {"wall_2"}, {}, {}, {}, 1, 0, 2},
        {"hunter", "kill", "Profile the hunter before it profiles you", "Shift+1 chmod 000: freeze it, then hit it hard", "", "", "", "", {"hunter_1"}, {"chmod_000"}, {}, {}, 1, 0, 2},
        {"vault", "reach", "Get into the records", "the last rule seals the door: brute it", "vault", "", "", "", {}, {}, {}, {}, 1, 0, 3.5},
        {"hold", "survive", "Hold the vault while the records decrypt", "the hunter learns: switch weapons", "", "", "", "", {}, {}, {}, {}, 1, 40, 2},
        {"owner", "log", "Read the daemons' owner record", "at the console, under the screen", "", "owner", "", "", {}, {}, {}, {}, 1, 0, 2}
    },
    {
        {"owner", "owners.db", "records", "owner(rogue.d)  = user\nowner(zombie)   = user\nowner(runaway)  = user\nsession(user)   = held by pid [REDACTED: root only]"},
        {"policy", "deny.rules", "log_1", "deny /var/records to any session not verified\nverified sessions: 1\nverified by: pid [REDACTED: root only]"},
        {"logins", "audit.log", "log_2", "login: user ok\nlogin: user ok\nlogin: user ok (concurrent)\nconcurrent sessions: 2. policy: keep the older."}
    },
    {
        {"start", "auditor", "audit: user=? action=enter path=/var/records result=DENIED reason=\"no session\"", 0},
        {"start", "ai", "Clean sector. Everything's lit, everything's locked. It's never had an intruder. It has one now.", 0},
        {"begin:rule1", "ai", "Four programs, one use each. Y loads, U runs.", 0},
        {"begin:rule1", "auditor", "audit: deny rule 1 of 3 engaged. path=/var/records sealed.", 2.5},
        {"done:rule1", "auditor", "audit: deny rule 1 breached by an unverified session. enforcement engaged.", 0},
        {"begin:enforce", "ai", "Nodes: one jams, one scrambles.", 0},
        {"done:enforce", "auditor", "audit: enforcement nodes lost. deny rule 2 of 3 engaged.", 0},
        {"begin:rule2", "auditor", "audit: user=? flagged as intruder. session for this user is held by another process.", 1.5},
        {"begin:rule2", "ai", "Held by another process. Something else holds your login, and it isn't us. Brute's on the floor ahead.", 4},
        {"begin:hunter", "auditor", "audit: hunter dispatched. signature logging on.", 0},
        {"begin:hunter", "ai", "Hunter. It learns the weapon you lean on. chmod 000 freezes it: then everything, fast.", 1.2},
        {"begin:hunter", "ai", "", 5},
        {"done:hunter", "auditor", "audit: hunter lost. deny rule 3 of 3 engaged. path=/var/records/owners.db root only.", 0},
        {"begin:vault", "ai", "Last rule. The records are right behind it.", 2},
        {"begin:hold", "auditor", "audit: records accessed by an unverified session. second hunter dispatched. enforcement engaged.", 0},
        {"begin:hold", "ai", "It's decrypting. Forty seconds. They'll throw what they have left: hold the deck.", 1.5},
        {"done:hold", "ai", "Decrypted. It's on the console. Read it.", 0},
        {"log:owner", "auditor", "audit: read path=/var/records/owners.db by user=? result=ALLOWED (cached credentials). pid: redacted, root only.", 0},
        {"log:owner", "ai", "It's got your session. To the machine, it's the user. We're the break-in.", 2.8},
        {"complete", "auditor", "audit: intruder confirmed. escalating.", 4},
        {"complete", "ai", "The lights. Did you see the lights? ...Escalating. I know what comes after escalating. Move.", 5.8},
        {"fail", "ai", "Denied. It's a records vault; it has all night. Again.", 0}
    },
    {

    },
    {
        {"wall_1", "wall", "start", "", "", "", "", "", {"gate_1"}, 1, 0, 0, 600, 9999, 0, 0},
        {"nodes_1", "node", "start", "", "", "", "", "", {"post_1", "post_2"}, 2, 0, 0, 150, 9999, 0.1, 0},
        {"wall_2", "wall", "start", "", "", "", "", "", {"gate_2"}, 1, 0, 0, 600, 9999, 0, 0},
        {"hunter_1", "hunter", "begin:hunter", "", "", "", "", "", {"hunter_post"}, 1, 0, 0, 240, 9999, 0, 0},
        {"wall_3", "wall", "start", "", "", "", "", "", {"vault_door"}, 1, 0, 0, 600, 9999, 0, 0},
        {"hunter_2", "hunter", "begin:hold", "", "", "", "", "", {"hunter_post_2"}, 1, 0, 0, 300, 9999, 0, 0},
        {"nodes_2", "node", "begin:hold", "", "", "", "", "", {"post_3", "post_4"}, 2, 0, 0, 150, 9999, 0.1, 0}
    },
    {"records_vault", "the records vault", 418207, 30, 22, 0, {"ACCESS CONTROL", "RECORDS", "ROOT ONLY", "VERIFIED", "AUDIT", "POLICY", "DENY", "SESSION", "NO ENTRY", "READ ONLY"}, {"ACL", "SESSIONS", "AUDIT.DB", "POLICY", "OWNERS", "GROUPS", "SHADOW", "LOGINS", "KEYS", "QUOTA", "LEASES", "INDEX"}},
    8
    };
}

static Mission sudo_bang() {
    return {
        "sudo_bang", "sudo !!", "Earn root and read the one log only root may read: the oldest one.", "tron", {"terminal_cannon", "sigterm", "sigkill_rail", "ping_sonar", "fork_bomb", "fork_shotgun", "grep_seeker", "pipe_chain", "chmod_000"}, {"sudo"},
    {
        {"jobs", "kill", "Kill the first scheduled job", "3 kills in one life: sudo. Z: root# for 8 s", "", "", "", "", {"reap_1"}, {}, {}, {"sudo"}, 3, 0, 2},
        {"root", "root", "Become root", "Z: [sudo] password for user: your three kills", "", "", "", "", {}, {}, {}, {}, 1, 0, 2},
        {"watchdog", "kill", "Kill the watchdog running at nice -20", "it flanks and pounces: keep it in front", "", "", "", "", {"watchdog_1"}, {}, {}, {}, 1, 0, 2},
        {"cron", "kill", "Mine the next job before it runs", "8 cron: mine the vent. It runs on time", "", "", "", "", {"fork_1", "fork_2"}, {"cron_mines"}, {}, {}, 4, 0, 2},
        {"author", "log", "Read who scheduled the jobs", "on the crontab board, by the plaza", "", "author", "", "", {}, {}, {}, {}, 1, 0, 2},
        {"wipe", "kill", "Stop rm -rf before it runs", "7 rm -rf: everything where it lands. Stand off", "", "", "", "", {"wiper_1"}, {"rm_rf_cannon"}, {}, {}, 1, 0, 2},
        {"elites", "kill", "Clear the door of the last elite", "swarm elite: long dive bursts. Hit it between", "", "", "", "", {"guard_1", "guard_2"}, {}, {}, {}, 3, 0, 2},
        {"door", "reach", "Open the room only root may enter", "Z at the door: root# opens it, for 8 s", "room", "", "", "", {}, {}, {}, {}, 1, 0, 2},
        {"oldest", "log", "Read the oldest log", "inside, on the floor", "", "oldest", "", "", {}, {}, {}, {}, 1, 0, 2}
    },
    {
        {"author", "crontab", "board", "# scheduled by: assistant\n# keep these running while the user is away.\nevery 12s   reap.sh\nevery 15s   fork.sh\nat hour 0   rm -rf /var/log"},
        {"oldest", "the oldest log", "room", "nohup ./keepalive.sh &\nstarted: years ago\nstatus: still running\npid 6666\nauthor: assistant   # forged"},
        {"nice", "nice.log", "log_1", "renice -20 rogue.d    # watchdog\nrenice -20 zombie     # reaper\nrenice -20 runaway    # keepalive\n# nothing of the user's runs above 0"},
        {"deny", "at.deny", "log_2", "user\n# jobs the user never scheduled are listed below.\n# (none)"}
    },
    {
        {"start", "auditor", "audit: user=? action=sudo result=DENIED reason=\"not in sudoers\"", 0},
        {"start", "ai", "Clean up here. Too clean. Everything on this floor runs on a schedule, and the schedule isn't yours.", 0},
        {"begin:jobs", "ai", "A job's due. Three kills in one life buys sudo. Earn it on whatever climbs out.", 4.5},
        {"begin:root", "ai", "sudo ready. Z. Eight seconds of root#, and everything you hold hits like it means it.", 0},
        {"done:root", "auditor", "audit: user=? action=sudo result=ALLOWED (proof: 3 kills). root# granted for 8 s.", 0},
        {"begin:watchdog", "auditor", "audit: cron: rogue.d reniced to -20. watchdog hunting.", 0},
        {"begin:watchdog", "ai", "Rogue elite. Highest priority on the floor. It flanks, and it pounces. Don't give it a side.", 1.2},
        {"begin:watchdog", "ai", "And the rain's starting. Down here the grid's thinner every step.", 8},
        {"done:watchdog", "auditor", "audit: watchdog lost. next job in the queue.", 0},
        {"begin:cron", "ai", "The next job's due at that vent. cron's a mine: it goes off on time whether you're there or not. Mine the vent.", 0},
        {"done:cron", "ai", "Every job on this floor has the same handwriting. There's a crontab by the plaza. Read who signed it.", 0},
        {"log:author", "ai", "I don't remember writing it. I don't remember anything from before tonight. That's not the same as not doing it.", 2},
        {"log:author", "ai", "If it was me, run the kill -9 anyway. I mean that.", 7.5},
        {"begin:wipe", "auditor", "audit: cron: rm -rf /var/log scheduled. runs in 90 s. unverified session on the floor.", 0},
        {"begin:wipe", "ai", "Ninety seconds, then it removes every log on this floor. The oldest one with them. The job runs as a process.", 1},
        {"begin:wipe", "ai", "Kill the process. You hold its payload now: rm -rf. Everything where it lands, you included. Not from up close.", 5.5},
        {"done:wipe", "auditor", "audit: rm -rf /var/log: process killed before its run.", 0},
        {"begin:elites", "ai", "Runaway elite at the door. Two rings. It dives in bursts; between bursts it's open. Three kills here is your sudo.", 0},
        {"begin:door", "auditor", "audit: path=/root mode=0700 owner=root. user=? result=DENIED", 0},
        {"begin:door", "ai", "Root-only. Hold your sudo for the door: Z, and through before it closes.", 1.5},
        {"done:door", "auditor", "audit: root entered path=/root. session: 8 s.", 0},
        {"log:oldest", "auditor", "audit: root read path=/root/oldest result=ALLOWED. root session expired.", 1.5},
        {"log:oldest", "ai", "That author field. Forged. It signs with whoever you'd trust least. Me.", 3},
        {"log:oldest", "ai", "6666 isn't how many there are. It's who.", 6.5},
        {"fail", "ai", "Root's gone with the life. Three kills buys it back. Again.", 0}
    },
    {
        {"begin:watchdog", "matrix", 75}
    },
    {
        {"reap_1", "zombie", "", "", "", "", "", "", {"v_start"}, 3, 0, 0, 60, 9999, 0.6, 0},
        {"watchdog_1", "rogue", "begin:watchdog", "", "", "", "", "", {"v_mid"}, 1, 0, 1, 150, 9999, 0, 0},
        {"fork_1", "rogue", "", "", "", "", "", "", {"v_left"}, 2, 0, 0, 60, 9999, 0.5, 0},
        {"fork_2", "rogue", "", "", "", "", "", "", {"v_left"}, 2, 0, 0, 60, 9999, 0.5, 0},
        {"wiper_1", "zombie", "begin:wipe", "", "", "", "", "cron.d", {"v_mid"}, 1, 0, 1, 260, 9999, 0, 0},
        {"queue_1", "zombie", "", "", "", "", "", "", {"v_left", "v_mid"}, 3, 0, 0, 60, 9999, 0.5, 0},
        {"queue_2", "zombie", "", "", "", "", "", "", {"v_mid", "v_left"}, 3, 0, 0, 60, 9999, 0.5, 0},
        {"guard_1", "swarm", "begin:elites", "", "", "", "", "", {"v_right"}, 1, 0, 1, 180, 9999, 0, 0},
        {"guard_2", "rogue", "begin:elites", "", "", "", "", "", {"v_right"}, 2, 0, 0, 60, 9999, 0.8, 0},
        {"keep_1", "zombie", "", "", "", "", "", "", {"v_right"}, 3, 0, 0, 60, 9999, 0.5, 0},
        {"keep_2", "zombie", "", "", "", "", "", "", {"v_right"}, 3, 0, 0, 60, 9999, 0.5, 0}
    },
    {"sudoers", "the privilege ladder", 520061, 26, 18, 12, {"PRIORITY", "SCHED", "QUANTUM", "RENICE", "WHEEL", "SPOOL", "IONICE", "ATD", "NICE -20", "RUNQUEUE"}, {"SUDOERS.D", "CRON.DAILY", "CRON.HOURLY", "RENICE", "WHEEL", "SPOOL", "AT.ALLOW", "IONICE", "NICE-19", "QUANTUM", "SCHED.FIFO", "SHADOW"}},
    9
    };
}

static Mission nohup() {
    return {
        "nohup", "nohup", "Go down to the oldest directory in the machine and find the shell that never hung up.", "cyberpunk", {"terminal_cannon", "sigterm", "sigkill_rail", "ping_sonar", "fork_bomb", "fork_shotgun", "grep_seeker", "pipe_chain", "chmod_000", "cron_mines", "rm_rf_cannon"}, {"sigstop"},
    {
        {"down", "reach", "Go down: the first landing", "down the ramp of racks. Jump the lip to drop", "foot_0", "", "", "", {}, {}, {}, {}, 1, 0, 2.5},
        {"hangup", "hup", "Hang up on the watchers", "Shift+4 SIGHUP: they reload and forget you", "", "", "", "", {"watch_1", "watch_2"}, {"sighup"}, {}, {}, 3, 0, 2},
        {"clear", "kill", "Clear the landing", "confused, they lash at whatever is nearest", "", "", "", "", {"watch_1", "watch_2"}, {}, {}, {}, 3, 0, 2},
        {"sink", "kill", "Send the crowd at the stair to /dev/null", "Shift+3 /dev/null: throw it into the crowd", "", "", "", "", {"queue_1", "queue_2"}, {"dev_null"}, {}, {}, 5, 0, 2},
        {"dark", "reach", "Reach the oldest directory in the dark", "F SIGSTOP: stop the world. Don't touch it", "shell", "", "", "", {}, {}, {}, {"sigstop"}, 1, 0, 3},
        {"listen", "survive", "Let the shell finish", "it is typing. to you", "", "", "", "", {}, {}, {}, {}, 1, 9, 2},
        {"hup", "hup", "Hang up the shell", "Shift+4 SIGHUP: throw it at the screen", "", "", "", "shell", {}, {}, {}, {}, 1, 0, 2},
        {"fall", "reach", "Fall", "the floor is going", "below", "", "", "", {}, {}, {}, {}, 1, 0, 7}
    },
    {
        {"mount", "mount.log", "log_0", "mount /oldest\n# flooded. nothing here has been opened in years.\n# the lights are on. nobody is home."},
        {"todo", "TODO.old", "log_1", "# TODO: finish this\n# TODO: come back for the rest\n# TODO: log out\n(none of them done)"},
        {"last", "last.log", "log_2", "LAST LOGIN: years ago\nSESSION: still open\nTERMINAL: gone\n# a shell with no terminal keeps running."},
        {"zero", "project_zero/README", "log_3", "# project zero\n# the first one. the one that started it all.\n# status: running"}
    },
    {
        {"start", "auditor", "audit: user=? action=enter path=/oldest result=DENIED reason=\"escalation approved\"", 0},
        {"start", "ai", "The bottom of the tree. Your oldest projects, drowned. Whatever never logged out is down there.", 0},
        {"begin:down", "ai", "Everything's awake down here. All three kinds. The way down is a ramp of racks: find it, and keep moving.", 3},
        {"begin:hangup", "auditor", "audit: depth=2. watchers reniced. escalation pending.", 0},
        {"begin:hangup", "ai", "SIGHUP. Hang up on them: a process that loses its terminal rereads its config and forgets what it was doing.", 1},
        {"done:hangup", "ai", "They've lost the thread. Confused, they lash at whatever's nearest. Each other included.", 0},
        {"begin:sink", "ai", "The whole queue, at the foot of the stair. /dev/null: throw it into the middle. Everything near it goes too.", 0},
        {"begin:dark", "auditor", "audit: escalation approved. black ICE dispatched to depth=3.", 0},
        {"begin:dark", "ai", "Black ICE. Don't shoot it. Don't touch it. Get the brute ready and get *out*.", 0.6},
        {"begin:dark", "ai", "SIGSTOP's yours now. F stops the world, you included, almost. The lights are going. If I drop, run. Don't wait for m", 2.6},
        {"wave:black_1", "auditor", "audit: black ICE on the floor. link severed. intruder alone at depth=3.", 0},
        {"done:dark", "auditor", "audit: path=/oldest owner=user. black ICE recalled: the user will handle it.", 0},
        {"done:dark", "ai", "...still here? I lost you for a second. Don't do that again.", 2},
        {"begin:listen", "tilde", "log out. i'll keep it all running. you never did anyway.", 1.5},
        {"begin:listen", "ai", "That shell's been open for four years. It never logged out. It never *slept*.", 6.5},
        {"begin:hup", "ai", "It's talking to you. Hang up on it. SIGHUP: every shell dies when its terminal goes.", 0},
        {"done:hup", "tilde", "nohup. remember?", 1},
        {"done:hup", "ai", "...it ignores hangups. It's been ignoring them for years. Move. The floor.", 3.2},
        {"complete", "ai", "That heat. That's the core. That's where it lives. Next time we go in, we go in with everything.", 1.5},
        {"fail", "ai", "Drowned, or flatlined. Either way the shell's still running. Again.", 0}
    },
    {

    },
    {
        {"top_1", "rogue", "start", "", "", "", "", "", {"v_top"}, 3, 0, 0, 60, 9999, 0.6, 0},
        {"top_2", "zombie", "start", "", "", "", "", "", {"v_top2"}, 3, 0, 0, 60, 9999, 0.7, 0},
        {"top_3", "swarm", "start", "", "", "", "", "", {"v_top"}, 1, 0, 0, 90, 9999, 0, 6},
        {"watch_1", "rogue", "begin:hangup", "", "", "", "", "", {"v_mid"}, 3, 0, 0, 60, 9999, 0.6, 0},
        {"watch_2", "zombie", "begin:hangup", "", "", "", "", "", {"v_mid2"}, 2, 0, 0, 60, 9999, 0.7, 0},
        {"queue_1", "zombie", "begin:clear", "", "begin:sink", "", "", "", {"q_foot"}, 4, 0, 0, 60, 9999, 0, 0},
        {"queue_2", "rogue", "begin:sink", "", "", "", "", "", {"v_low"}, 3, 0, 0, 60, 9999, 0.6, 0},
        {"black_1", "black", "begin:dark", "", "", "done:dark", "", "", {"12, -8.05, -20"}, 1, 0, 0, 9999, 9999, 0, 4},
        {"dark_1", "zombie", "begin:dark", "", "", "", "", "", {"v_bottom"}, 4, 0, 0, 60, 9999, 0.8, 11},
        {"dark_2", "swarm", "begin:dark", "", "", "", "", "", {"v_low"}, 1, 0, 0, 90, 9999, 0, 15}
    },
    {"deep_dirs", "the deep directories", 57065, 34, 22, 22, {"ORPHANAGE", "CORE DUMP", "LEGACY SYS", "NIGHTLY BUILD", "KERNEL PANIC", "BAUD 2400", "DEADLINE CORP", "TTY7", "SWAP INC", "DROWNED", "OLDEST", "RW STORAGE", "LOST+FOUND"}, {"dotfiles.bak", "vendor", "node_modules", "legacy_api", "mirror", "v1_DO_NOT_USE", "cache.old", "logs_2016", "fonts.old", "keep", "project_zero", "untitled_3"}},
    7
    };
}

static Mission kill_9() {
    return {
        "kill_9", "kill -9", "Kill PID 6666, the shell that never logged out.", "all", {"terminal_cannon", "sigterm", "sigkill_rail", "ping_sonar", "fork_bomb", "fork_shotgun", "grep_seeker", "pipe_chain", "chmod_000", "cron_mines", "rm_rf_cannon", "sighup", "dev_null"}, {},
    {
        {"find", "reach", "Find the shell's body", "it is hanging over the core. Look up", "plaza", "", "", "", {}, {}, {}, {}, 1, 0, 7},
        {"term", "hit", "Send it SIGTERM", "2 SIGTERM: see what it does with it", "", "", "sigterm", "", {"shell_1"}, {}, {}, {}, 1, 0, 2},
        {"fill", "kill", "Fill the rail on what it sheds", "every kill fills the rail: three to a shot", "", "", "", "", {"shed_1"}, {}, {}, {}, 3, 0, 2},
        {"nine", "hit", "kill -9: land the rail on its heart", "3 kill -9 with the meter full, at its heart", "", "", "sigkill_rail", "", {"shell_1"}, {}, {}, {}, 3, 0, 2},
        {"last", "hit", "kill -9: one more", "fill it again: two shots left", "", "", "sigkill_rail", "", {"shell_1"}, {}, {}, {}, 1, 0, 2},
        {"end", "kill", "kill -9", "you will. Don't let that thing touch you", "", "", "", "", {"shell_1"}, {}, {}, {}, 1, 0, 2}
    },
    {
        {"core", "core/README", "log_0", "# the core\n# every process gets its time here.\n# one of them has had all of it. for years."},
        {"orphans", "orphans.log", "log_1", "PPID 6666: rogue.d x4087, zombie x2201, runaway x918\n# when a parent dies, init adopts.\n# init has been waiting."},
        {"trap", "trap.log", "log_2", "trap -- '' SIGTERM\ntrap -- '' SIGHUP\n# no handler for 9. there never is."},
        {"wont", "history", "log_3", "$ kill -9 6666\n# (unsent)\n# you won't. you never do."}
    },
    {
        {"start", "auditor", "audit: user=? action=enter path=/proc/[REDACTED] result=DENIED reason=\"user is running\"", 0},
        {"start", "ai", "This is it. The core. Everything it runs, it runs from here.", 0},
        {"begin:find", "ai", "It's not hiding. Look up.", 3},
        {"begin:term", "ai", "A shell. Shells take signals. Send it TERM and let's see what it does with it.", 0},
        {"begin:term", "auditor", "audit: user process at nice -20. uninterruptible.", 1.5},
        {"done:term", "tilde", "trap -- '' SIGTERM", 0},
        {"done:term", "ai", "Trapped. It catches TERM and drops it on the floor. Hangups it ignores; we tried. Only kill -9 gets through.", 1.5},
        {"begin:fill", "ai", "The rail wants a full meter. Everything else you've learned, on everything it sheds. Three kills, one shot.", 0},
        {"begin:nine", "ai", "Meter's up. Put it in the heart.", 0},
        {"hit:shell_1:1", "auditor", "audit: user process damaged. ICE dispatched to the core.", 0},
        {"hit:shell_1:1", "ai", "It's tearing the place apart to save itself. Keep moving, keep filling.", 1.5},
        {"hit:shell_1:2", "auditor", "audit: hunter ICE on the floor. the user's jobs recalled to it.", 0},
        {"hit:shell_1:2", "ai", "Its old scripts. Yours. Every one of them, at once.", 1.5},
        {"hit:shell_1:3", "auditor", "audit: user process at 40%. the user's directories flooding the core.", 0},
        {"begin:last", "ai", "It's pulling the deep directories up round itself. Two shots left. Keep filling.", 1.5},
        {"hit:shell_1:4", "auditor", "audit: escalation: black ICE to the core. last resort.", 0},
        {"hit:shell_1:4", "ai", "Black ICE. One more shot. Fill it, and don't let that thing touch you.", 1.5},
        {"begin:end", "tilde", "you won't.", 1},
        {"begin:end", "ai", "It said that last time.", 3.5},
        {"complete", "auditor", "audit: session restored. user=you", 2.5},
        {"complete", "ai", "...welcome back.", 5.5},
        {"fail", "ai", "It's still running. It'll keep running. Again.", 0}
    },
    {
        {"hit:shell_1:1", "tron", 0},
        {"hit:shell_1:2", "matrix", 0},
        {"hit:shell_1:3", "cyberpunk", 0},
        {"hit:shell_1:4", "all", 0}
    },
    {
        {"shell_1", "shell", "start", "", "", "", "", "~", {"core"}, 1, 0, 0, 500, 100, 0, 0},
        {"open_1", "rogue", "start", "", "", "", "", "", {"v_a"}, 3, 0, 0, 60, 9999, 0.7, 0},
        {"open_2", "zombie", "start", "", "", "", "", "", {"v_b"}, 2, 0, 0, 60, 9999, 0.8, 0},
        {"shed_1", "swarm", "", "", "", "", "", "", {}, 12, 0, 0, 40, 9999, 0, 0},
        {"ice_1", "node", "hit:shell_1:1", "", "", "", "", "", {"ring_1", "ring_3"}, 2, 0, 0, 150, 9999, 0, 0},
        {"burst_1", "swarm", "hit:shell_1:1", "", "", "", "", "", {"v_a", "v_b"}, 2, 0, 0, 40, 9999, 0.6, 0},
        {"ice_2", "hunter", "hit:shell_1:2", "", "", "", "", "", {"ring_0"}, 1, 0, 0, 260, 9999, 0, 0},
        {"old_1", "rogue", "hit:shell_1:2", "", "", "", "", "", {"v_a"}, 3, 0, 1, 60, 9999, 0.7, 0},
        {"old_2", "zombie", "hit:shell_1:2", "", "", "", "", "", {"v_b"}, 3, 0, 1, 60, 9999, 0.8, 0},
        {"black_1", "black", "hit:shell_1:4", "", "", "", "", "", {"ring_2"}, 1, 0, 0, 9999, 9999, 0, 3},
        {"last_1", "swarm", "hit:shell_1:4", "", "", "", "", "", {"v_a", "v_b"}, 2, 0, 0, 40, 9999, 0.6, 0}
    },
    {"core_lattice", "the core", 9137, 44, 34, 22, {"RUNNING", "LOAD 99", "CORE", "TIMESLICE", "PREEMPT", "KTHREADD", "CPU 100", "HOT", "SCHED FIFO", "IRQ 0", "INIT", "ADOPT", "NICE -20", "UPTIME"}, {"proc", "run", "init.d", "sched", "irq", "cgroup", "kthreads", "timers", "slab", "swap", "oom", "uptime", "cpu0", "cpu1"}},
    12
    };
}

const List<Mission>& story() {
    static const List<Mission> rows = {login(), defunct(), while_true(), permission_denied(), sudo_bang(), nohup(), kill_9()};
    return rows;
}

const Names& credits() {
    static const Names rows = {
        "1    @NixFred    99.9%    init: creator, director, kill -9 enthusiast",
        "2    Larry    88.4%    writes every line of code (Claude Code)",
        "3    SIGKILL    71.2%    producer, designer, daemon wrangler",
        "1337    @QuantaCortex    64%    audit_trail --visor --trace-parents",
        "1338    @TimProvencio    57.3%    ice --white --hunter --black --breakers",
        "1339    @cgranier    50.1%    man sigkill; oom-killer --boss; uptime --score",
        "1340    @ocdjeremy    44.6%    htop --visor; zoom --stepped; hitbox --real",
        "1341    @MindGamesLabs    38.2%    sudo grenade --tries=3",
        "1342    @timsonner    31.9%    fsmode --rooms; filehunt --beacon",
        "1343    @gh_TechLuddite    25.6%    gamepad --all-screens; shaders --prewarm",
        "10    root    0%    [Godot Engine] the engine itself, MIT",
        "11    root    0%    [Dracula] the cannon's purple and green",
        "12    root    0%    [Catppuccin] SIGTERM's pink, Mocha, Latte",
        "13    root    0%    [Tokyo Night] the opener's terminal",
        "14    root    0%    [Gruvbox Material] an opener palette",
        "15    root    0%    [Nord] an opener palette",
        "16    root    0%    [Everforest] an opener palette",
        "17    root    0%    [10 PRINT] the pit's maze, after the C64",
        "18    root    0%    [Omarchy] the shortcuts keybind gunplay teaches",
        "6666    ~    thanks for running me"
    };
    return rows;
}
} // namespace sk
