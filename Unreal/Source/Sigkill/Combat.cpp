#include "Session.h"
namespace sk
{
double Session::trace(V p, V d, double limit) const
{
    for (auto& box : cover)
    {
        V q = box.pos - p;
        double a = 0, b = limit;
        auto clip = [&](double x, double v, double half)
        {
            if (std::abs(v) < 1e-7)
            {
                if (std::abs(x) > half)
                    b = -1;
                return;
            }
            a = std::max(a, x / v - half / std::abs(v));
            b = std::min(b, x / v + half / std::abs(v));
        };
        clip(q.x, d.x, box.half.x);
        clip(q.y, d.y, box.half.y);
        clip(q.z, d.z, box.half.z);
        if (a <= b)
            limit = a;
    }
    return limit;
}
void Session::move(double dt, const Input& in)
{
    ads += (double(in.aim) - ads) * std::min(1., dt * 14);
    yaw += in.dx * (1 - .35 * ads);
    pitch = std::clamp(pitch + in.dy * (1 - .35 * ads), -1.55, 1.55);
    V wish = (dir(yaw) * in.forward + dir(yaw + tau / 4) * in.right);
    if (wish.len() > 1)
        wish = wish.unit();
    bool ground = player.z <= floor(player.x) + .01;
    V speed = velocity.flat();
    slide -= dt;
    if (ground && slide < -.5 && in.slide && speed.len() > 4.5)
    {
        speed = speed.unit() * std::min(12., speed.len() + 4.5);
        slide = .9;
    }
    if (slide > 0)
        speed = speed.unit() * std::max(0., speed.len() - 10 * dt);
    else
    {
        V change = wish * (in.crouch ? 3.5 : 7.) - speed;
        speed = speed + change.unit() * std::min(change.len(), dt * (ground ? (wish.len() > 0 ? 60 : 36) : 18));
    }
    if (in.jump && ground)
    {
        velocity.z = 6;
        slide = 0;
        ground = false;
    }
    velocity = speed + V{0, 0, velocity.z - 14.7 * dt};
    V next = player + velocity * dt;
    next.x = std::clamp(next.x, -30., 30.);
    next.y = std::clamp(next.y, -16., 16.);
    auto block = [&](V p, double x, double y)
    {
        if (std::abs(next.x - p.x) < x && std::abs(next.y - p.y) < y)
        {
            if (std::abs(player.x - p.x) >= x)
                next.x = player.x;
            else
                next.y = player.y;
        }
    };
    for (auto& box : cover)
        block(box.pos, box.half.x + .32, box.half.y + .32);
    for (auto& e : enemies)
        if (e.kind() == "wall")
            block(e.pos, .65, 17.);
    if (level == 4 && root <= 0 && player.x < 22)
        block({23, 0}, 1, 17);
    if (next.z < floor(next.x) || (ground && velocity.z <= 0))
    {
        next.z = floor(next.x);
        velocity.z = 0;
    }
    player = next;
    lift += ((slide > 0 ? 1.1 : in.crouch ? 1.3 : 1.65) - lift) * std::min(1., dt * 14);
}
void Session::damage(Foe& e, double amount, int source)
{
    if (e.hp <= 0 || e.kind() == "black" || e.asleep || (!e.wave->seal.empty() && !events.count(e.wave->seal)))
        return;
    if (goal().kind == "hup" && relevant(e) && !e.marked)
        return;
    if (e.kind() == "shell")
    {
        if (goal().id == "term" && source == 1)
        {
            progress = 1;
            confirm = .2;
        }
        if (source != 2 || step < 3)
            return;
        hits++;
        event("hit:shell_1:" + std::to_string(hits));
        if (goal().kind == "hit")
            progress++;
    }
    if (e.kind() == "hunter" && source == e.adapted)
        amount *= .4;
    e.adapted = source;
    if (e.frozen > 0)
    {
        amount += 40;
        e.frozen = 0;
    }
    e.hp -= std::min(amount * (root > 0 ? 1.5 : 1), e.wave->cap);
    confirm = .21;
    if (e.hp > 0)
        return;
    addFx(e.pos, e.pos, "derezz", .85);
    reaped[e.wave->id]++;
    if (relevant(e) && goal().kind == "kill")
        progress++;
    kills++;
    charge++;
    rail = std::min(3, rail + 1);
    health = std::min(100., health + 5);
    if (e.kind() == "parent")
        for (auto& other : enemies)
            if (other.kind() == "zombie")
                other.hp = 0;
}

void Session::combat(double dt, const Input& in)
{
    root -= dt;
    cloak -= dt;
    decoy -= dt;
    ping -= dt;
    hurt -= dt;
    confirm -= dt;
    kick = std::max(0., kick - 7 * dt);
    if (in.root && charge >= 3 && skills.count("sudo") && root <= 0)
    {
        root = 8;
        charge -= 3;
    }
    if (in.cycle)
        breaker = (breaker + 1) % 4;
    if (in.breaker && budget && skills.count("breakers"))
    {
        if (breaker == 2)
        {
            cloak = 8;
            budget--;
        }
        else if (breaker == 3)
        {
            ghost = player;
            decoy = 8;
            budget--;
        }
        else
            for (auto& e : enemies)
                if ((e.kind() == "wall" || e.kind() == "node" || e.kind() == "hunter") &&
                    (e.pos - eye()).len() < (breaker ? 15 : 6))
                {
                    damage(e, breaker ? 400 : 1000, -2);
                    budget--;
                    break;
                }
    }
    if (in.slot >= 0 && in.slot < 13 && guns[in.slot].owned && weapon != in.slot)
    {
        previous = weapon;
        weapon = in.slot;
        reload = 0;
        kick = .6;
    }
    for (int i : {3, 11, 12})
        if (!guns[i].ammo && guns[i].next <= age)
            guns[i].ammo = 2;
    // Integrate timed objects separately. A split may append children only after this pass.
    List<Device> children;
    for (auto& d : devices)
    {
        double delta = dt * (slow ? .3 : 1.);
        if (d.flight > 0)
        {
            double h = std::min(d.flight, delta);
            d.pos = d.pos + d.motion * h - V{0, 0, 7 * h * h};
            d.motion.z -= 14 * h;
            d.flight -= h;
            if (d.pos.z < floor(d.pos.x) + .35)
            {
                d.pos.z = floor(d.pos.x) + .35;
                d.flight = 0;
            }
        }
        d.fuse -= delta;
        if (d.slot == 11 && d.fuse < 1.2)
        {
            for (auto& e : enemies)
            {
                if (e.asleep || e.kind() == "wall" || e.kind() == "shell" || e.kind() == "core" ||
                    e.kind() == "parent")
                    continue;
                V pull = (d.pos - e.pos).flat();
                if (pull.len() < 9)
                    e.pos = e.pos + pull * std::min(1., delta * 3.);
            }
        }
        if (d.slot == 7 && d.fuse > 0)
            for (auto& e : enemies)
                if ((e.pos - d.pos).len() < 2.8)
                    d.fuse = 0;
        if (d.fuse > 0)
            continue;
        double radius = d.slot == 12 ? 7 : d.slot == 11 ? 9 : 4;
        addFx(d.pos, {radius, 0, 0}, d.slot == 11 ? "sink" : "pulse", .55);
        if (d.slot == 12 && goal().prop == "shell" && (point("shell") - d.pos).len() < 7)
            progress++;
        for (auto& e : enemies)
            if ((e.pos - d.pos).len() <= radius)
            {
                if (d.slot == 12)
                {
                    if (!e.marked && relevant(e) && goal().kind == "hup")
                    {
                        progress++;
                        e.marked = true;
                    }
                    e.confused = 4;
                }
                else
                    damage(e, d.slot == 11 ? 500 : arsenal()[d.slot].damage, d.slot);
            }
        if (d.slot == 3 && d.depth < 3)
            for (int side : {-1, 1})
                children.push_back({d.pos + dir(d.depth * 1.55) * side * 1.3, 3, .5, d.depth + 1});
    }
    std::erase_if(devices, [](auto& d) { return d.fuse <= 0; });
    devices.insert(devices.end(), children.begin(), children.end());

    auto& gun = guns[weapon];
    auto& spec = arsenal()[weapon];
    if (reload > 0)
    {
        if ((reload -= dt) <= 0)
        {
            int n = std::min(gun.extra, spec.size - gun.ammo);
            gun.ammo += n;
            gun.extra -= n;
        }
        return;
    }
    if ((in.reload || (in.fire && gun.ammo == 0)) && gun.extra > 0 && gun.ammo < spec.size)
    {
        reload = spec.reload;
        return;
    }
    if (!in.fire || gun.next > age || (gun.ammo == 0 && root <= 0) || (weapon == 2 && rail < 3))
        return;
    V aim = dir(yaw, pitch), p = eye();
    gun.next = age + spec.interval * (jammed ? 2 : 1);
    if (gun.ammo > 0 && root <= 0)
        --gun.ammo;
    if (weapon == 2)
        rail = 0;
    kick = 1;
    if (weapon == 8)
    {
        ping = 5;
        addFx(p, {18, 0, 0}, "pulse", 1.2);
        for (auto& e : enemies)
            if ((e.pos - p).len() < 18 && e.asleep && e.wave->id.starts_with("rain_"))
            {
                e.asleep = false;
                event("woke:" + e.wave->id);
            }
        return;
    }
    if (weapon == 3 || weapon == 7 || weapon == 11 || weapon == 12)
    {
        if (!gun.ammo)
            gun.next = age + (weapon == 3 ? 6 : weapon == 11 ? 16 : weapon == 12 ? 12 : spec.interval);
        double dist = weapon == 7 ? 1.8 : std::clamp(10. + pitch * 10, 2., 17.);
        for (auto& e : enemies)
            if ((e.pos - p).unit().dot(aim) > .96 && weapon != 7)
                dist = std::min(dist, (e.pos - p).len());
        V q = p + aim * trace(p, aim, dist);
        q.z = floor(q.x) + .35;
        double flight = weapon == 7 ? .25 : .78;
        V speed = (q - p) * (1. / flight) + V{0, 0, 7 * flight};
        devices.push_back({p, weapon, weapon == 7 ? 30. : weapon == 11 ? 1.6 : 1.2, 0, speed, flight});
        return;
    }
    if (weapon == 2)
    {
        double limit = trace(p, aim, spec.range);
        for (auto& e : enemies)
        {
            if (e.kind() != "wall" || std::abs(aim.x) < .0001)
                continue;
            double t = (e.pos.x - p.x) / aim.x;
            if (t > 0 && t < limit && std::abs(p.y + t * aim.y) < 17 && std::abs(p.z + t * aim.z - e.pos.z) < 2.5)
                limit = t;
        }
        for (auto& e : enemies)
        {
            V offset = e.pos - p;
            double t = offset.dot(aim);
            if (t > 0 && t <= limit + .001 && (offset - aim * t).len() < e.rad)
                damage(e, spec.damage, weapon);
        }
        addFx(p + dir(yaw + tau / 4) * .22 + aim * .72 - V{0, 0, .18}, p + aim * limit, "rail", .12);
        return;
    }
    for (int i = 0; i < spec.pellets; i++)
    {
        double spread = spec.spread * tau / 360 * std::sqrt(double(i) / spec.pellets);
        V ray = dir(yaw + cos(i * 2.4) * spread, pitch + sin(i * 2.4) * spread);
        double range = trace(p, ray, spec.range);
        if (ray.z < -.001)
            range = std::min(range, (p.z - floor(p.x)) / -ray.z);
        Foe* target = nullptr;
        for (auto& e : enemies)
        {
            if (e.hp <= 0 || e.asleep)
                continue;
            V delta = e.pos - p;
            double t = delta.dot(ray);
            double r = e.rad + (weapon == 5 && in.aim ? t * .18 : 0);
            if (t > 0 && t < range && (delta - ray * t).len() < r)
            {
                range = t;
                target = &e;
            }
        }
        V end = target ? target->pos : p + ray * range;
        addFx(p + dir(yaw + tau / 4) * .22 + aim * .72 - V{0, 0, .18}, end, "shot", .12);
        if (weapon == 6)
        {
            addFx(end, {6, 0, 0}, "pulse", .6);
            for (auto& e : enemies)
                if ((e.pos - end).len() < 6)
                    damage(e, spec.damage, weapon);
            if ((end - player).len() < 4)
                health -= 25;
        }
        else if (target)
        {
            if (weapon == 9)
            {
                target->frozen = 3;
                continue;
            }
            damage(*target, spec.damage, weapon);
            if (weapon == 10)
            {
                std::set<int> visited{target->serial};
                for (int hop = 0; hop < 5; hop++)
                {
                    Foe* next = nullptr;
                    double best = 9;
                    for (auto& e : enemies)
                        if (!visited.count(e.serial) && e.hp > 0 && (end - e.pos).len() < best)
                        {
                            next = &e;
                            best = (end - e.pos).len();
                        }
                    if (!next)
                        break;
                    visited.insert(next->serial);
                    addFx(end, next->pos, "shot", .25);
                    end = next->pos;
                    damage(*next, spec.damage, weapon);
                }
            }
        }
    }
}

void Session::attack(double dt)
{
    dark = false;
    jammed = false;
    for (auto& e : enemies)
    {
        auto& k = e.kind();
        if (e.asleep || k == "wall" || k == "core" || k == "parent" || k == "shell")
            continue;
        if (k == "black")
            dark = true;
        e.frozen -= dt;
        e.confused -= dt;
        if (e.frozen > 0 || cloak > 0)
            continue;
        V dest = decoy > 0 ? ghost : player;
        if (e.confused > 0)
            dest = e.pos + dir(clock * 2 + e.serial) * 8;
        V delta = (dest - e.pos).flat();
        double distance = delta.len();
        if (k == "node")
        {
            if (distance < 8)
                jammed = true;
            continue;
        }
        double speed = k == "black" ? 3.3 : k == "zombie" ? 1.7 : k == "swarm" ? 5 : k == "hunter" ? 4 : 3;
        bool ranged = k == "hunter" || k == "swarm";
        if (distance > (ranged ? 6 : 1.15))
        {
            V steer = delta.unit();
            for (auto& other : enemies)
                if (&e != &other)
                {
                    V away = (e.pos - other.pos).flat();
                    if (away.len() < 1.5)
                        steer = steer + away.unit() * (1.5 - away.len());
                }
            for (auto& box : cover)
            {
                V away = (e.pos - box.pos).flat();
                if (away.len() < 2.45)
                {
                    V tangent = V{-steer.y, steer.x};
                    steer = steer + away.unit() * .95 + tangent * (tangent.dot(away) > 0 ? 1.1 : -1.1);
                }
            }
            e.pos = e.pos + steer.unit() * (speed * dt);
            e.pos.z = floor(e.pos.x) + (k == "swarm" ? 2.05 + .4 * sin(clock * 3 + e.serial) : e.rad + .3);
        }
        e.attack -= dt;
        if (distance < (ranged ? 12 : 1.7) && e.attack <= 0 && e.confused <= 0)
        {
            V d = eye() - e.pos;
            if (trace(e.pos, d.unit(), d.len()) < d.len())
                continue;
            e.attack = 1.65;
            addFx(e.pos, dest + V{0, 0, 1.2}, "incoming", .23);
            if (decoy <= 0 && hurt <= 0)
            {
                health -= k == "black" ? 100 : k == "hunter" ? 13 : 8;
                hurt = .5;
            }
        }
    }
    if (health <= 0)
        fail();
}
}
