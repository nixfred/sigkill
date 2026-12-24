#include "Session.h"
#include <map>

namespace sk
{
double Session::floor(double x) const
{
    if (level != 5)
        return 0;
    return -4.5 * (std::clamp((x + 17) / 8, 0., 1.) + std::clamp((x - 4) / 8, 0., 1.));
}
V Session::point(const Str& id) const
{
    static const std::map<Str, V> points = {{"plaza", {1, 0}},         {"gate", {20, 0}},
                                            {"below", {28, 0}},        {"shop", {5, 4}},
                                            {"daemon_3", {16, -3}},    {"field_edge", {-6, 0}},
                                            {"field", {5, 0}},         {"vault", {22, 0}},
                                            {"records", {27, 0}},      {"room", {26, 0}},
                                            {"board", {2, -4}},        {"foot_0", {-8, 0}},
                                            {"shell", {23, 0}},        {"core", {6, 0}},
                                            {"log_0", {-17, -5}},      {"log_1", {6, -4}},
                                            {"log_2", {-7, 6}},        {"log_3", {17, 6}},
                                            {"east", {-12, 10}},       {"west", {-12, -10}},
                                            {"trail", {-3, 0}},        {"plaza_n", {14, 0}},
                                            {"plaza_e", {8, 10}},      {"plaza_w", {8, -10}},
                                            {"mid_w", {-3, -8}},       {"near_exit", {16, 7}},
                                            {"far", {29, -6}},         {"nest", {26, 0}},
                                            {"post", {20, 3}},         {"line", {4, 1}},
                                            {"gate_1", {-14, 0}},      {"gate_2", {1, 0}},
                                            {"vault_door", {17, 0}},   {"post_1", {-8, -4}},
                                            {"post_2", {-8, 4}},       {"hunter_post", {12, 0}},
                                            {"hunter_post_2", {4, 0}}, {"post_3", {20, 6}},
                                            {"post_4", {20, -6}},      {"v_start", {-12, 2}},
                                            {"v_mid", {0, 2}},         {"v_left", {9, -7}},
                                            {"v_right", {13, 7}},      {"v_top", {-14, 6}},
                                            {"v_top2", {-16, -6}},     {"v_mid2", {-1, -2}},
                                            {"q_foot", {10, 1}},       {"v_bottom", {28, -9}},
                                            {"v_low", {13, 3}},        {"12, -8.05, -20", {15, -9}},
                                            {"v_a", {14, -6}},         {"v_b", {14, 6}},
                                            {"core_a", {0, -9}},       {"core_b", {0, 9}},
                                            {"core_c", {16, -9}},      {"core_d", {16, 9}}};
    auto it = points.find(id);
    V pos;
    if (it != points.end())
        pos = it->second;
    else if (id.starts_with("rain_"))
        pos = {-16. + (id.back() - '1') * 2, (id.back() % 2 ? 1. : -1.) * 5};
    else if (id.starts_with("ring_"))
        pos = V{5, 0} + dir((id.back() - '0') * tau / 4) * 11;
    else
    {
        unsigned seed = 17;
        for (char c : id)
            seed = seed * 31 + unsigned(c);
        pos = dir((seed % 301) * tau / 301) * 12;
    }
    pos.z = floor(pos.x);
    return pos;
}

V Session::destination() const
{
    if (goal().kind == "log")
        for (auto& l : mission().logs)
            if (l.id == goal().log)
                return point(l.at);
    if (!goal().prop.empty())
        return point(goal().prop);
    if (!goal().at.empty())
        return point(goal().at);
    double best = 1000;
    V out = player;
    for (auto& e : enemies)
        if (relevant(e) && (e.pos - player).len() < best)
        {
            out = e.pos;
            best = (e.pos - player).len();
        }
    return out;
}

bool Session::relevant(const Foe& e) const
{
    auto& ids = goal().waves;
    return !arena && std::find(ids.begin(), ids.end(), e.wave->id) != ids.end();
}
void Session::begin(int index, bool freePlay)
{
    *this = Session{};
    level = index;
    arena = freePlay;
    style = mission().style;
    for (int i = 0; i < 13; i++)
    {
        auto& w = arsenal()[i];
        guns[i] = {w.size, w.reserve, 0, arena};
    }
    for (int i = 0; i < (arena ? 7 : level); i++)
        skills.insert(story()[i].abilities.begin(), story()[i].abilities.end());
    for (int side : {-1, 1})
        for (int i = 0; i < 4; i++)
        {
            V p = {-20. + 12 * i, side * (i % 2 ? 12. : 9.), 0};
            if (level == 2 && i == 3)
                continue;
            p.z = floor(p.x) + 1.25;
            cover.push_back({p, {1.3, 1.2, 1.25}});
        }
    give(mission().loadout);
    if (!arena)
    {
        event("start");
        enter();
    }
}
void Session::give(const Names& ids)
{
    for (auto& id : ids)
        for (int i = 0; i < 13; i++)
            if (arsenal()[i].id == id)
                guns[i].owned = true;
}
void Session::event(const Str& id)
{
    if (arena || !events.insert(id).second)
        return;
    for (auto& l : mission().lines)
        if (l.event == id)
            queue.push_back({age + l.wait, l.speaker, l.text});
    for (auto& s : mission().shifts)
        if (s.event == id)
        {
            style = s.target;
            transition = 1;
            shiftLeft = s.seconds;
        }
    for (auto& w : mission().waves)
    {
        if (w.event == id)
            spawners.push_back({&w, clock + w.delay});
        if (w.wake == id)
        {
            for (auto& e : enemies)
                if (e.wave == &w)
                    e.asleep = false;
            event("woke:" + w.id);
        }
        if (w.withdraw == id)
            for (auto& e : enemies)
                if (e.wave == &w)
                    e.hp = 0;
    }
}
void Session::enter()
{
    elapsed = 0;
    progress = 0;
    give(goal().arms);
    if (goal().kind == "kill")
        for (auto& id : goal().waves)
            progress += reaped[id];
    skills.insert(goal().unlocks.begin(), goal().unlocks.end());
    event("begin:" + goal().id);
    if (level == 4)
        nextJob = clock;
    if (goal().id == "cores" || goal().id == "fill")
        nextFork = clock;
    if (goal().kind == "hup" && goal().prop.empty())
        weapon = 12;
}

// Use stable in-game PIDs. A process never changes parents as targets move.
void Session::link(Foe& child)
{
    const auto& kind = child.kind();
    if (kind == "black" || kind == "wall" || kind == "node" || kind == "hunter")
        return;
    auto nearest = [&](const Str& type)
    {
        double best = 1e6;
        for (const auto& candidate : enemies)
        {
            if (candidate.serial == child.serial || candidate.hp <= 0 || candidate.fuse > 0 ||
                candidate.kind() != type)
                continue;
            double d = (candidate.pos - child.pos).len();
            if (d < best)
            {
                best = d;
                child.parent = candidate.pid();
            }
        }
    };
    if (arena)
    {
        if (kind == "swarm")
            nearest("swarm");
        if (!child.parent && (kind == "zombie" || kind == "swarm"))
            nearest("rogue");
    }
    else if (level == 1 && kind == "zombie")
        nearest("parent");
    else if (level == 2 && kind == "swarm")
        nearest("core");
    else if (level == 6 && kind != "shell")
        nearest("shell");
}

void Session::sever(const Foe& parent)
{
    for (auto& child : enemies)
    {
        if (child.parent != parent.pid() || child.hp <= 0)
            continue;
        child.parent = 1;
        if (audit)
            addFx(parent.pos, child.pos, "sever", .42);
        // Mission counts belong to their scripts. Only free arena lines can cascade.
        if (audit && arena && child.wave->seal.empty() && (child.kind() == "zombie" || child.kind() == "swarm"))
            child.fuse = .42;
    }
}

void Session::spawn(const Wave& w, int n)
{
    V p = w.points.empty() ? point(level == 6 ? "core" : "field") : point(w.points[n % w.points.size()]);
    if (w.id == "queue")
        p.y += 1.44 * (n - 4.5);
    else if (w.count > 1 || w.points.empty())
        p = p + dir((n + 1) * 2.4) * (w.points.empty() ? 3. : 1.5);
    if (arena)
        p = {26 * cos(serial * 2.4), 14 * sin(serial * 2.4), 0};
    double r = w.kind == "shell"                        ? 2.6
               : w.kind == "wall"                       ? 1.8
               : w.kind == "parent" || w.kind == "core" ? 1.55
               : w.kind == "swarm"                      ? .52
               : n < w.elites                           ? 1.15
                                                        : .8;
    p.z = floor(p.x) + (w.kind == "shell" ? 6.5 : w.kind == "swarm" ? 2.2 : r + .3);
    Foe e{&w, p, ++serial, w.health, r};
    e.asleep = !w.wake.empty() && !events.count(w.wake);
    if (w.kind == "black")
    {
        e.tell = 6;
        e.rad = 1.25;
        e.pos.z = floor(p.x) + 2.2;
    }
    link(e);
    enemies.push_back(e);
    if (!arena && (w.kind == "parent" || w.kind == "shell"))
        for (auto& child : enemies)
            if (!child.parent)
                link(child);
    addFx(p, p, "spawn", .45);
}

void Session::waves()
{
    if (arena)
    {
        if (clock >= nextRound)
        {
            for (auto& e : enemies)
                if (e.kind() == "black")
                    e.hp = 0;
            ++arenaRound;
            // A stable seed gives each round one roll and at most one arrival.
            unsigned roll = (unsigned(mission().city.seed) + unsigned(arenaRound) * 2654435761u);
            roll ^= roll >> 16;
            iceDue = roll % 100u < unsigned(std::min(40, 20 + (arenaRound - 2) * 10))
                         ? nextRound + 20 + (roll / 100) % 21
                         : 0;
            nextRound += 90;
        }
        if (iceDue > 0 && clock >= iceDue)
        {
            for (const auto& wave : story()[5].waves)
                if (wave.kind == "black")
                    spawn(wave, 0);
            iceDue = 0;
        }
        if (clock >= nextJob && enemies.size() < 14)
        {
            static const int types[][2] = {{0, 0}, {1, 7}, {2, 0}, {3, 3}, {3, 1}};
            auto& t = types[serial % 5];
            spawn(story()[t[0]].waves[t[1]], 0);
            nextJob = clock + std::max(.65, 2.4 - kills * .025);
        }
        return;
    }
    for (int t : {4, 16, 28, 120, 150, 180})
        if (clock >= t && clock < t + .15)
            event("at:" + std::to_string(t));
    auto living = [&](const Str& id)
    {
        return std::count_if(enemies.begin(), enemies.end(),
                             [&](auto& e) { return e.wave->id == id && e.hp > 0; });
    };
    for (auto& w : mission().waves)
    {
        if (!w.after.empty() && events.count("sent:" + w.after) && living(w.after) <= w.left &&
            events.insert("chain:" + w.id).second)
            spawners.push_back({&w, clock + w.delay});
    }
    if (level == 4 && clock >= nextJob)
    {
        Str id = goal().id;
        Str prefix = id == "jobs"   ? "reap_"
                     : id == "cron" ? "fork_"
                     : id == "wipe" ? "queue_"
                     : id == "door" ? "keep_"
                                    : "";
        nextJob = clock + (id == "door" ? 20 : id == "cron" ? 15 : 12);
        for (auto& w : mission().waves)
            if (!prefix.empty() && w.id.starts_with(prefix) && !living(w.id))
                spawners.push_back({&w, clock});
    }
    if ((level == 6 && step >= 2) || (level == 2 && step == 4))
    {
        Str id = level == 6 ? "shed_1" : "kids";
        if (clock >= nextFork && living(id) < 3)
        {
            for (auto& w : mission().waves)
                if (w.id == id)
                {
                    event("wave:" + id);
                    for (int i = 0; i < 3; i++)
                        spawn(w, i);
                }
            nextFork = clock + (level == 6 ? 6 : 11);
        }
    }
    // Events can enqueue another wave. Keep a local cursor until dispatch finishes.
    const size_t pending = spawners.size();
    for (size_t index = 0; index < pending; ++index)
    {
        auto s = spawners[index];
        auto& w = *s.wave;
        if (!w.withdraw.empty() && events.count(w.withdraw))
            continue;
        while (s.sent < w.count && s.due <= clock)
        {
            if (!s.sent)
                event("wave:" + w.id);
            spawn(w, s.sent++);
            s.due += w.interval;
        }
        if (s.sent == w.count)
            event("sent:" + w.id);
        spawners[index] = s;
    }
    std::erase_if(spawners, [&](auto& s) { return s.sent == s.wave->count || events.count(s.wave->withdraw); });
}

void Session::advance()
{
    if (arena || dead || won)
        return;
    auto& g = goal();
    for (auto& l : mission().logs)
    {
        bool locked = false;
        for (int i = step + 1; i < int(mission().goals.size()); i++)
            if (mission().goals[i].log == l.id)
                locked = true;
        if (!locked && !read.count(l.id) && (point(l.at) - player).len() < 2)
        {
            read.insert(l.id);
            event("log:" + l.id);
            reading = 8;
            terminal = l.name + "\n" + l.text;
        }
    }
    if (g.kind == "reach")
    {
        bool denied = g.id == "door" && root <= 0;
        if (g.id == "vault")
            for (auto& e : enemies)
                if (e.wave->id == "wall_3" && e.hp > 0)
                    denied = true;
        if (!denied && (destination() - player).len() <= g.radius)
            progress = 1;
    }
    if (g.kind == "survive" && elapsed >= g.seconds)
        progress = 1;
    if (g.kind == "log" && read.count(g.log))
        progress = 1;
    if (g.kind == "root" && root > 0)
        progress = 1;
    if (g.id == "cores")
    {
        if (elapsed >= 165)
            event("cache:50");
        if (elapsed >= 247.5)
            event("cache:75");
        if (elapsed >= 330)
        {
            fail();
            return;
        }
    }
    if (g.id == "wipe" && elapsed >= 30)
    {
        fail();
        return;
    }
    if (progress < g.count)
        return;
    give(g.gives);
    event("done:" + g.id);
    if (step + 1 == int(mission().goals.size()))
    {
        won = true;
        elapsed = 0;
        enemies.clear();
        dark = false;
        event("complete");
    }
    else
    {
        step++;
        enter();
    }
}
void Session::fail()
{
    dead = true;
    elapsed = 0;
    queue.clear();
    cool = 0;
    event("fail");
}

void Session::tick(double dt, const Input& in)
{
    age += dt;
    cool -= dt;
    reading -= dt;
    transition = std::max(0., transition - dt);
    if (cool <= 0 && !queue.empty())
    {
        auto it = std::min_element(queue.begin(), queue.end(), [](auto& a, auto& b) { return a.due < b.due; });
        if (it->due <= age)
        {
            caption = it->text;
            who = it->by;
            cool = std::clamp(caption.size() * .036, 2., 5.);
            queue.erase(it);
        }
    }
    for (auto& fx : effects)
        fx.left -= dt;
    std::erase_if(effects, [](auto& fx) { return fx.left <= 0; });
    if (dead || won)
    {
        elapsed += dt;
        return;
    }
    if (in.stop && skills.count("sigstop") && (slow || energy >= .25))
        slow = !slow;
    if (in.audit)
        audit = !audit;
    energy = std::clamp(energy + dt * (slow ? -.15 : .055), 0., 1.);
    if (energy <= 0)
        slow = false;
    scan = in.vision && skills.count("code_rain_vision") && sight > 0;
    sight = std::clamp(sight + dt * (scan ? -.33 : in.vision ? 0 : .16), 0., 1.);
    double world = dt * (slow ? .3 : 1.);
    clock += world;
    elapsed += world;
    if (shiftLeft > 0 && (shiftLeft -= world) <= 0)
        style = mission().style;
    waves();
    move(dt * (slow ? .9 : 1.), in);
    for (auto& e : enemies)
        if (e.fuse > 0 && (e.fuse -= dt) <= 0 && e.hp > 0)
        {
            e.hp = 0;
            addFx(e.pos, e.pos, "derezz", .8);
            sever(e);
        }
    if (skills.count("breakers"))
    {
        if (clock >= nextDrop && pickups.size() < 2)
        {
            V at = point(dropIndex % 2 ? "log_1" : "log_0");
            if (!pickups.empty() && (pickups.front().pos - at).len() < 1)
                at = point(dropIndex % 2 ? "log_0" : "log_1");
            pickups.push_back({at, dropIndex++ % 4});
            nextDrop = clock + 20;
        }
        std::erase_if(pickups,
                      [&](const auto& item)
                      {
                          if ((player - item.pos).len() > 1.4 || programs[item.slot] >= 2)
                              return false;
                          ++programs[item.slot];
                          addFx(item.pos, {1.4, 0, 0}, "pulse", .4);
                          return true;
                      });
    }
    combat(dt, in);
    std::erase_if(enemies, [](auto& e) { return e.hp <= 0; });
    attack(world);
    blackout = std::clamp(blackout + (dark ? world / 2 : -world / 1.5), 0., 1.);
    advance();
}
}
