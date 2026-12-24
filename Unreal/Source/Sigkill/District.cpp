#include "District.h"
#include <random>

namespace sk
{
static constexpr V X{1, 0, 0}, Y{0, 1, 0}, Z{0, 0, 1};
void Geometry::hoop(V p, V a, V b, double r, double width, Skin skin, int n, double spin)
{
    auto at = [&](double t) { return p + a * (r * cos(t)) + b * (r * sin(t)); };
    for (int j = 0; j < n; j++)
        strut(at(spin + j * tau / n), at(spin + (j + 1) * tau / n), width, skin);
}

Opening Opening::camera(double seconds)
{
    const double retreat = std::clamp((seconds - 40.8) / 9.2, 0., 1.);
    double d = std::clamp((seconds - 50) / 18.4, 0., 1.);
    // Accelerate down the middle of the stack, brake into a short landing bounce.
    double z = 308 * (1 - d * d * (3 - 2 * d));
    double bank = sin(tau * .5 * d), yaw = tau * d * d * (3 - 2 * d);
    double landed = std::max(seconds - 68.4, 0.);
    return {{-24. + 16. * (1. - retreat * retreat * (3 - 2 * retreat)) + 10 * bank, 3. * sin(yaw) * bank,
             1.65 + z - .16 * sin(landed * 14) * exp(-landed * 6)},
            yaw,
            -.97 * bank};
}

void Geometry::copy(double t)
{
    if (t <= 82.6 || t >= Opening::FireBy)
        return;

    constexpr double xStart = -10.0, xEnd = -19.4, stepDist = (xStart - xEnd) / 11.0, stanceY = 0.24;
    const double build = std::clamp(t - 82.6, 0.0, 1.0);
    const double revealZ = -0.12 + build * 3.12;
    const double walkU = std::clamp((t - 83.6) / 10.0, 0.0, 1.0);
    const double walking = std::clamp(std::min(walkU, 1. - walkU) * 16., 0., 1.);
    const double idleT = std::max(0.0, t - 93.6);
    const double idle = std::clamp(idleT / 0.6, 0.0, 1.0);
    const double breath = std::sin(idleT * 1.9) * idle;
    const bool flicker = idle > 0.2 && (std::sin(t * 37.0) * std::sin(t * 61.0 + 1.3) > 0.72);
    const Skin seamSkin = flicker ? Rose : Crimson;
    const Skin rimSkin = flicker ? Ice : Mint;

    auto scaleAt = [&](double z)
    {
        double g = std::clamp((revealZ - z) / 0.32, 0.0, 1.0);
        return g * g * (3.0 - 2.0 * g);
    };
    auto emitBox = [&](V p, V sz, Skin skn, double yaw = 0.0, double pitch = 0.0)
    {
        double g = scaleAt(p.z);
        if (g > 0.02)
            box(p, sz * g, skn, yaw, pitch);
    };
    auto emitStrut = [&](V a, V b, double w, Skin skn)
    {
        double g = scaleAt((a.z + b.z) * 0.5);
        if (g > 0.02)
            strut(a, b, w * g, skn);
    };

    const double glyphGrow = std::clamp((t - 82.6) / 0.6, 0.0, 1.0);
    const double glyphSpin = (t - 82.6) * 0.18;
    hoop({xStart, 0.0, 0.006}, X, Y, 1.15 * glyphGrow, 0.045, Crimson, 6, glyphSpin);
    hoop({xStart, 0.0, 0.006}, X, Y, 0.72 * glyphGrow, 0.03, Rose, 6, -glyphSpin);
    for (int k = 0; k < 2; ++k)
    {
        double rw = std::fmod(std::max(0.0, t - 82.6) * 0.45 + k * 0.5, 1.0);
        if (t < 87.6)
            hoop({xStart, 0.0, 0.004}, X, Y, 0.9 + rw * 1.4, 0.022 * (1.0 - rw), Crimson, 6, glyphSpin * 0.5);
    }

    const double stepPos = walkU * 12.0;
    const int stepIdx = std::min(11, static_cast<int>(std::floor(stepPos)));
    const double frac = (walkU >= 1.0) ? 1.0 : (stepPos - stepIdx);
    const double smooth = frac * frac * (3.0 - 2.0 * frac);
    double footX[2] = {xStart, xStart};
    double footZ[2] = {0.0, 0.0};
    if (walkU >= 1.0)
    {
        footX[0] = xEnd;
        footX[1] = xEnd;
    }
    else if (walkU > 0.0)
    {
        const int swing = stepIdx & 1;
        const int plant = 1 - swing;
        const double fromX = xStart - std::max(0, stepIdx - 1) * stepDist;
        const double toX = xStart - std::min(11, stepIdx + 1) * stepDist;
        footX[plant] = xStart - stepIdx * stepDist;
        footX[swing] = fromX + (toX - fromX) * smooth;
        footZ[swing] = 0.16 * std::sin(0.5 * tau * frac);
    }

    for (int k = 0; k < 12; ++k)
    {
        const double tLand = 83.6 + (k + 1) * (10.0 / 12.0);
        if (t >= tLand)
        {
            const double age = t - tLand;
            const double lx = xStart - std::min(11, k + 1) * stepDist;
            const double ly = ((k & 1) == 0 ? 1.0 : -1.0) * stanceY;
            hoop({lx, ly, 0.005}, X, Y, 0.24 + std::min(0.06, age * 0.15), age < 0.5 ? 0.032 : 0.02,
                 age < 0.35 ? Rose : Crimson, 6, 0.5236);
        }
    }

    const double bodyX = 0.5 * (footX[0] + footX[1]);
    const double stepBob = walking * (-0.035 * std::abs(std::sin(0.5 * tau * frac)));
    const double swayY = walking * 0.03 * std::sin(0.5 * tau * stepPos);
    const double hipZ = 1.24 + stepBob;
    const double leanX = -0.07 * walking;
    const V pelvis{bodyX, swayY, hipZ};
    const V chest{bodyX + leanX, swayY * 0.6, 1.65};

    for (int side = 0; side < 2; ++side)
    {
        const double s = (side == 0) ? 1.0 : -1.0;
        const V hip{pelvis.x, pelvis.y + s * 0.20, pelvis.z};
        const V ankle{footX[side], s * stanceY, footZ[side] + 0.09};
        const V delta = ankle - hip;
        const double L1 = 0.66, L2 = 0.64;
        const double dist = std::clamp(delta.len(), 0.25, L1 + L2 - 0.015);
        const V uDir = delta.unit();
        const double a = (L1 * L1 - L2 * L2 + dist * dist) / (2.0 * dist);
        const double h = std::sqrt(std::max(0.0, L1 * L1 - a * a));
        const V fwd{-1.0, 0.0, 0.0};
        const V bend = (fwd - uDir * fwd.dot(uDir)).unit();
        const V knee = hip + uDir * a + bend * h;

        emitBox(hip, {0.14, 0.13, 0.12}, seamSkin);
        emitStrut(hip, knee, 0.17, Obsidian);
        emitStrut(hip + V{-0.04, s * 0.05, 0.0}, knee + V{-0.04, s * 0.04, 0.0}, 0.03, rimSkin);
        emitBox(knee, {0.13, 0.12, 0.11}, seamSkin);
        emitBox(knee + V{-0.06, 0.0, 0.02}, {0.06, 0.11, 0.14}, Obsidian);
        emitStrut(knee, ankle, 0.14, Obsidian);
        emitStrut(knee, knee + (ankle - knee) * .61, .19, Night);
        emitStrut(knee + V{-.1, 0, 0}, knee + (ankle - knee) * .5 + V{-.1, 0, 0}, .028, seamSkin);
        emitStrut(knee + V{-0.05, 0.0, -0.04}, ankle + V{-0.05, 0.0, 0.05}, 0.032, rimSkin);
        emitBox(ankle, {0.11, 0.10, 0.07}, seamSkin);
        const double fz = footZ[side];
        emitBox({footX[side] - 0.04, s * stanceY, fz + 0.042}, {0.32, 0.14, 0.084}, Obsidian);
        emitBox({footX[side] - 0.14, s * stanceY, fz + 0.052}, {0.12, 0.13, 0.06}, rimSkin);
    }

    emitBox(pelvis, {0.26, 0.46, 0.18}, Obsidian);
    emitBox(pelvis + V{-0.03, 0.0, -0.08}, {0.20, 0.48, 0.028}, rimSkin);
    emitBox({bodyX + leanX * 0.4, swayY * 0.8, hipZ + 0.16}, {0.22, 0.34, 0.14}, Night);
    emitBox({bodyX + leanX * 0.4, swayY * 0.8, hipZ + 0.16}, {0.24, 0.36, 0.045}, seamSkin);
    emitBox({chest.x, chest.y, 1.54 + breath * 0.01}, {0.32, 0.56, 0.24}, Obsidian);
    emitBox({chest.x - 0.01, chest.y, 1.76 + breath * 0.018}, {0.36, 0.72, 0.28}, Obsidian);
    emitBox({chest.x - 0.16, chest.y, 1.76 + breath * 0.018}, {0.06, 0.64, 0.24}, Obsidian);
    for (int side = 0; side < 2; ++side)
    {
        const double s = (side == 0) ? 1.0 : -1.0;
        emitStrut({chest.x - 0.16, chest.y + s * 0.32, 1.56}, {chest.x - 0.18, chest.y + s * 0.36, 1.88}, 0.028,
                  rimSkin);
        for (int j = 0; j < 4; j++)
        {
            V a = chest + V{-.23, .14 * s, -.14 + j * .081};
            V b = a + V{.005, (.118 + .018 * j) * s, .086};
            emitStrut(a, b, .068, Night);
            emitStrut(a + V{-.036, 0, 0}, b + V{-.036, 0, 0}, .012, j == 3 ? seamSkin : Chrome);
        }
    }

    const double heartPulse = 1.0 + 0.14 * (walking > 0.5 ? std::sin(tau * stepPos) : std::sin(idleT * 2.4));
    const V heartPos{chest.x - 0.20, chest.y, 1.65};
    emitBox(heartPos, {0.07, 0.12 * heartPulse, 0.12 * heartPulse}, Crimson);
    emitBox(heartPos + V{-0.02, 0.0, 0.0}, {0.05, 0.07 * heartPulse, 0.07 * heartPulse}, Rose);
    if (scaleAt(heartPos.z) > 0.02)
        hoop(heartPos + V{-0.03, 0.0, 0.0}, Y, Z, 0.105 * heartPulse * scaleAt(heartPos.z), 0.022, seamSkin, 6,
             0.5236);

    for (int sp = 0; sp < 3; ++sp)
    {
        const double sz = 1.86 - sp * 0.16 + breath * 0.012;
        const double sl = 0.26 - sp * 0.04;
        const V base{chest.x + 0.16, chest.y, sz};
        const V tip = base + V{sl * 0.78, 0.0, sl * (0.62 - sp * 0.14)};
        emitStrut(base, tip, 0.055, Obsidian);
        emitStrut(base + V{0.02, 0.0, -0.02}, tip + V{-0.03, 0.0, 0.0}, 0.02, seamSkin);
    }

    const V neckBase{chest.x, chest.y, 1.91 + breath * 0.018};
    const V neckTop{chest.x - 0.02, chest.y, 2.02 + breath * 0.02};
    emitStrut(neckBase, neckTop, 0.13, Night);
    emitBox((neckBase + neckTop) * 0.5, {0.15, 0.15, 0.045}, seamSkin);

    for (int side = 0; side < 2; ++side)
    {
        const double s = (side == 0) ? 1.0 : -1.0;
        const double armSwing = -(footX[side] - bodyX) * 0.58 * walking;
        const V sh{chest.x, chest.y + s * (0.46 + breath * 0.012), 1.89 + breath * 0.02};
        const V elb = sh + V{armSwing * 0.55 + 0.04, s * 0.09, -0.46};
        const V wr = elb + V{armSwing * 0.75 - 0.18 - idle * 0.04, s * -0.03, -0.44};

        emitBox(sh, {0.16, 0.14, 0.14}, seamSkin);
        emitBox(sh + V{0.0, s * 0.07, 0.07}, {0.32, 0.26, 0.12}, Obsidian, 0.0, s * -0.12);
        emitBox(sh + V{0.0, s * 0.13, 0.11}, {0.28, 0.22, 0.04}, rimSkin, 0.0, s * -0.15);
        emitStrut(sh, elb, 0.13, Obsidian);
        emitStrut(sh, sh + (elb - sh) * .54, .196, Night);
        emitStrut(elb, elb + (wr - elb) * .65, .165, Obsidian);
        emitBox(wr + V{-.04, 0, -.07}, {.13, .12, .16}, Night);
        emitBox(elb, {0.11, 0.11, 0.10}, seamSkin);
        emitStrut(elb, wr, 0.11, Obsidian);
        emitStrut(elb + V{0.0, s * 0.045, 0.0}, wr + V{0.0, s * 0.04, 0.0}, 0.024, rimSkin);
        emitBox(wr, {0.09, 0.09, 0.06}, seamSkin);
        for (int cl = -1; cl <= 1; ++cl)
            emitStrut(wr, wr + V{-0.09 + cl * 0.02, s * (-0.02 + cl * 0.055), -0.25}, 0.028, Obsidian);
    }

    const V headC{chest.x - 0.04, chest.y, 2.22 + breath * 0.02};
    const double tilt = (0.18 * std::sin(idleT * 0.55) + 0.06 * std::sin(idleT * 1.4)) * idle;
    const V rAx{0.0, std::cos(tilt), std::sin(tilt)};
    const V uAx{0.0, -std::sin(tilt), std::cos(tilt)};
    const double faceR = 0.28;
    const double headScale = scaleAt(headC.z);
    if (headScale > 0.02)
    {
        auto facePt = [&](double u, double v, double dx)
        { return headC + V{dx, 0.0, 0.0} + rAx * (u * headScale) + uAx * (v * headScale); };
        for (int row = -1; row <= 1; ++row)
        {
            const double v = row * 0.12;
            const double hw = faceR * (row == 0 ? 0.84 : 0.62);
            strut(facePt(-hw, v, 0.01), facePt(hw, v, 0.01), 0.125 * headScale, Night);
        }
        hoop(headC, rAx, uAx, faceR * headScale, 0.055 * headScale, Obsidian, 6, 0.5236);
        hoop(headC + V{-0.01, 0.0, 0.0}, rAx, uAx, (faceR + 0.025) * headScale, 0.022 * headScale, rimSkin, 6,
             0.5236);

        const double gOff = flicker ? 0.014 : 0.0;
        const bool cursorOn = std::fmod(t * 1.1, 1.0) < 0.58 && !flicker;
        const double fg = -0.082;
        if (cursorOn)
            strut(facePt(-0.16, -0.095, fg), facePt(-0.045, -0.095, fg), 0.036 * headScale, Rose);
        strut(facePt(0.145, 0.095 + gOff, fg), facePt(0.025, gOff, fg), 0.036 * headScale, seamSkin);
        strut(facePt(0.025, gOff, fg), facePt(0.145, -0.095 + gOff, fg), 0.036 * headScale, seamSkin);

        const double crownSpin = 0.22 * (t - 82.6) + 0.5236;
        const double crownR = 0.48 * headScale;
        for (int j = 0; j < 6; ++j)
        {
            const double a0 = crownSpin + j * (tau / 6.0);
            const double a1 = crownSpin + (j + 1) * (tau / 6.0);
            const V p0 = headC + V{0.12, 0.0, 0.0} + rAx * (crownR * std::cos(a0)) + uAx * (crownR * std::sin(a0));
            const V p1 = headC + V{0.12, 0.0, 0.0} + rAx * (crownR * std::cos(a1)) + uAx * (crownR * std::sin(a1));
            strut(p0 + (p1 - p0) * 0.22, p1, 0.032 * headScale, seamSkin);
        }
    }
}

void Geometry::shaft()
{
    // Only the invented folders from demo_opener_data.gd belong in this scene.
    constexpr const char* paths[] = {
        "DOCUMENTS", "DOWNLOADS",       "PICTURES",           "DOTFILES",         "NOTES",       "CODE",
        "HOMELAB",   "RUST-PLAYGROUND", "HALF-FINISHED-GAME", "WEBSITE-REDESIGN", "NODE_MODULES"};
    constexpr int entries[] = {23, 147, 186, 17, 54, 4, 12, 9, 31, 18, 200};
    const V origin{-14, 0, 0};
    for (int tier = 0; tier < 11; tier++)
    {
        const V center = origin + Z * (299 - tier * 28.);
        double r = 20. + (10 - tier) * .52;
        Skin light = tier == 10 ? Crimson : Mint;
        hoop(center - Z * 13, X, Y, r, .62, Chrome, 48);
        hoop(center - Z * 12.52, X, Y, r - .15, .086, light, 48);
        for (int bay = 0; bay < 24; bay++)
        {
            double angle = tau * bay / 24.;
            V radial = dir(angle), side = dir(angle + tau / 4);
            V rack = center + radial * (r + 1.);
            box(rack, {2., r * .255, 27.8}, Night, angle);
            box(rack - radial * 1.16, {.34, r * .231, 24}, Obsidian, angle);
            box(rack - radial * 1.26 + side * 2.1, {.37, .11, 27.8}, Chrome, angle);
            int panels = 3 + entries[tier] / 30;
            for (int row = 0; row < panels; row++)
            {
                V panel = rack - radial * 1.44 + Z * (row * 2.3 - 9.6);
                box(panel, {.32, 3.9, 1.85}, Tile, angle);
                box(panel - radial * .18 - side * 1.5, {.06, .36, .12}, (row + bay) % 5 ? light : Arc, angle);
                box(panel - radial * .17 + side * .36, {.06, 2.54, .12}, Night, angle);
            }
        }
        double a = tau * (tier + .25) / 11.;
        sign(center + dir(a) * (r - 2.5), a, paths[tier], .235, light);
        sign(center - dir(a) * (r - 2.5), a + tau, paths[tier], .235, light);
    }
    sign({7., 0, 310}, 0, "USER@WORKSTATION", .17, Mint);
    for (int j = 0; j < 80; j++)
    {
        V ray = dir(j * tau / 80);
        box(origin + ray * 21 + Z * 6, {4., 1.6, 26.}, Night, j * tau / 80);
        if (ray.x < .84)
            box(origin + ray * 18.95 + Z * 6, {.15, .17, 23.}, j % 5 ? Crimson : Mint, j * tau / 80);
    }
    box(origin - Z * .22, {46., 46., .4}, Tile);
    for (int j = 0; j < 18; j++)
        hoop(origin + Z * .016, X, Y, 2.3 + .96 * j, j % 3 ? .045 : .1, j % 3 ? Chrome : Mint, 64);
    for (int j = 0; j < 6; j++)
        hoop(V{-10, 0, .05}, X, Y, 2. + .26 * j, .08, j % 2 ? Night : Crimson, 6);
    sign({-.5, -10, 7.3}, -.58, "NODE_MODULES", .16, Crimson);
}

// Fixed demo poses for comparing game builds to the offline geometry previews.
void Geometry::pose(Session& s, int index)
{
    const Mission& m = s.mission();
    s.clock = 4;
    s.age = 4;
    s.weapon = index == 6 ? 2 : index == 2 ? 8 : index == 1 ? 1 : 0;
    s.guns[s.weapon].owned = true;
    s.enemies.clear();
    s.spawners.clear();
    const char* goalId = nullptr;
    switch (index)
    {
    case 0:
        goalId = "pack";
        if (!m.waves.empty())
        {
            s.spawn(m.waves[0], 0);
            if (!s.enemies.empty())
                s.enemies[0].pos = {-19, -1.4, 1.1};
        }
        break;
    case 1:
        goalId = "queue";
        s.player = {-3, 4, 0};
        s.yaw = -.54;
        if (m.waves.size() > 3)
            for (int i = 0; i < 10; ++i)
                s.spawn(m.waves[3], i);
        break;
    case 2:
        goalId = "cores";
        s.player = {-9, 0, 0};
        if (m.waves.size() > 2)
            for (int i = 0; i < 4; ++i)
                s.spawn(m.waves[2], i);
        break;
    case 3:
        goalId = "hunter";
        if (!m.waves.empty())
            s.spawn(m.waves[0], 0);
        if (m.waves.size() > 3)
        {
            s.spawn(m.waves[3], 0);
            if (s.enemies.size() > 1)
                s.enemies[1].pos = {-18, 2, 1.4};
        }
        break;
    case 4:
        goalId = "elites";
        s.player = {4, 0, 0};
        s.pitch = .27;
        s.root = 3;
        for (int i = 0; i < 3; ++i)
            for (const auto& w : m.waves)
                if (w.kind == "swarm")
                {
                    s.spawn(w, 0);
                    if (!s.enemies.empty())
                        s.enemies.back().pos = {12. + i * 1.7, -5. + i * 1.6, 4. - i * .42};
                    break;
                }
        break;
    case 5:
        goalId = "dark";
        s.dark = true;
        s.blackout = .85;
        s.player = {12, 0, -9};
        s.pitch = .09;
        for (const auto& w : m.waves)
            if (w.kind == "black")
            {
                s.spawn(w, 0);
                if (!s.enemies.empty())
                {
                    s.enemies.back().tell = 0;
                    s.enemies.back().pos = {17., -.6, -6.8};
                }
            }
        break;
    case 6:
        goalId = "nine";
        s.rail = 3;
        if (!m.waves.empty())
            s.spawn(m.waves[0], 0);
        s.player = {-7, 0, 0};
        s.pitch = .22;
        break;
    default:
        break;
    }
    for (auto& foe : s.enemies)
        foe.asleep = false;
    if (goalId)
        for (int g = 0; g < static_cast<int>(m.goals.size()); ++g)
            if (m.goals[g].id == goalId)
            {
                s.step = g;
                s.progress = 0;
                break;
            }
    s.effects.clear();
    s.queue.clear();
    s.caption.clear();
    s.who.clear();
}

void Geometry::district(const Session& s)
{
    const auto& city = s.mission().city;
    std::minstd_rand rng(city.seed);
    auto rnd = [&]() { return double(rng()) / rng.max(); };
    bool wet = s.style == "cyberpunk", cache = s.style == "matrix";
    Skin accent = cache ? Jade : wet ? Rose : s.level == 3 ? Ice : Mint;
    Skin edge = s.level == 6 ? Gold : accent;
    const char* marquee[] = {"SCHED / 01", "LAST LOGIN",        "WHILE TRUE", "ACCESS DENIED",
                             "CRONTAB -L", "OLDEST / TTY NONE", "LOAD 99"};
    if (s.level == 4 || s.level == 5)
        sign({27, -12, s.floor(27) + 4.7}, -.23, marquee[s.level], .106, s.level == 4 ? Gold : Rose);
    else
        sign({31, 0, s.floor(31) + 6.8}, 0, marquee[s.level], .24, s.level == 3 ? Gold : edge);
    for (int j = 0; j < 6; j++)
    {
        int side = j % 2 ? 1 : -1;
        double x = -19. + (j / 2) * 19;
        sign({x, side * 17.2, s.floor(x) + 6}, side * tau / 4,
             (s.level == 1 && j == 2) ? "LAST LOGIN" : city.words[j % city.words.size()], .153,
             j % 3 ? accent : Gold);
    }
    // Individual slabs follow both ramps down into the deep directories.
    for (int i = -32; i < 32; i++)
    {
        double h = s.floor(i), dh = s.floor(i + 1) - h, tilt = atan(dh);
        for (int j = -18; j < 18; j += 3)
        {
            V p = {i + .5, j + 1.5, h + dh * .5};
            box(p - Z * .115, {sqrt(1 + dh * dh) - .014, 2.975, .22}, wet && rnd() < .38 ? Glass : Tile, 0, tilt);
            if (!wet && i % 3 == 0)
                box(p - X * .49 - Z * (dh * .49), {.017, 2.98, .014}, edge);
            if (!wet || j == -12 || j == 12)
                box(p - Y * 1.49, {sqrt(1 + dh * dh), .018, .012}, edge, 0, tilt);
            if (wet && j % 9 == 0)
            {
                for (int slat = 0; slat < 6; slat++)
                    box(p + X * (slat * .15 - .4) + Z * ((slat * .15 - .4) * dh), {.064, .5, .014}, Night, 0,
                        tilt);
            }
        }
        for (int k : {-1, 1})
        {
            V p = {i + .5, k * 16.8, h + dh * .5};
            box(p + Z * .48, {1.04, .65, 1.05}, Chrome, 0, tilt);
            box(p + Z * 1.03, {1.05, .2, .05}, accent, 0, tilt);
            if (i % 4 == 0)
            {
                box(p + Z * 3.5, {.7, .8, 7}, Obsidian);
                for (int rib = 0; rib < 4; rib++)
                    box(p + Z * (2 + rib * .19) - Y * (k * .42), {.42, .05, .065}, Gold);
            }
        }
    }
    for (auto& c : s.cover)
    {
        box(c.pos, c.half * 2, Obsidian);
        for (int k : {-1, 1})
        {
            box(c.pos + X * (k * 1.31), {.04, 2.15, 2.3}, Chrome);
            for (int i = -6; i <= 6; i++)
                box(c.pos + X * (k * 1.35) + Z * (i * .16), {.045, 1.8, .095}, Night);
            box(c.pos + Y * (k * 1.23) + Z * .95, {2.5, .055, .045}, accent);
        }
        box(c.pos + Z * 1.25, {2.7, 2.55, .1}, Chrome);
    }

    // A skyline made of directory spines, heat spreaders, and individual lit windows.
    for (int i = 0; i < city.towers + city.giants; i++)
    {
        double a = tau * (i + rnd() * .4) / (city.towers + city.giants);
        double r = i < city.towers ? 1. : 1.5;
        V foot = {cos(a) * (39 + 9 * rnd()) * r, sin(a) * (26 + 7 * rnd()) * r, -14};
        double h = 25 + rnd() * 47 * r, w = 4 + 5 * rnd();
        V along = dir(a), across = dir(a + tau / 4);
        Skin sign = wet && i % 3 == 0 ? Gold : accent;
        box(foot + Z * (h / 2), {w, w, h}, Obsidian, a);
        V face = foot - along * (w * .502);
        for (int j = -2; j <= 2; j++)
        {
            V spine = face + across * (j * w * .19);
            box(spine + Z * (h / 2), {.45, w * .05, h + 1}, Chrome, a);
            if (j == 2)
                box(spine - along * .24 + Z * h * .55, {.04, .044, h * .78}, sign, a);
            for (int row = 14; row < h - 1; row += 2)
                if (rnd() > .43)
                    box(spine + across * (w * .076) + Z * row, {.035, w * .09, .09 + rnd() * .33},
                        rnd() < .84 ? sign : Arc, a);
        }
        for (int j = 0; j < 3; j++)
            box(foot + Z * (h + j * .65), {w + 1 - j, w + 1 - j, .35}, Chrome, a);
    }
    // Ribbed arches carry power over the scheduler. The vault stacks them closely.
    for (int i = -28; i <= 28 && !wet && !cache && s.level != 6; i += s.level == 3 ? 4 : 8)
    {
        double h = s.floor(i);
        if (s.level == 4 && i > 10)
            continue;
        for (int k : {-1, 1})
        {
            V a = {double(i), 18. * k, h}, b = a + Z * 10, c = b - Y * (k * 7) + Z * 7;
            for (int t = -1; t <= 1; t++)
            {
                V dx = X * (t * .61);
                strut(a + dx, b + dx, .52, Chrome);
                strut(b + dx, c + dx, .52, Chrome);
                strut(c + dx, c + dx - Y * (k * 11), .52, Chrome);
            }
            strut(b - Y * (k * .42), c - Z * .42, .065, accent);
            strut(c - Z * .35, c - Z * .35 - Y * (k * 6), .076, Arc);
        }
    }
    if (cache)
    {
        for (int k : {-1, 1})
            for (int j = -7; j <= 7; j++)
            {
                V p = {4. * j, 19. * k, 4 + rnd() * 13};
                double angle = rnd() - .5;
                box(p, {3.1, 1.8, 17}, Night, 0, angle);
                for (int n = -1; n < 2; n++)
                {
                    V q = p - Y * (k * .96) + dir(0, angle) * n;
                    strut(q - dir(0, angle + tau / 4) * 8, q + dir(0, angle + tau / 4) * 8, .058, Jade);
                }
            }
        for (int i = 0; i < 7; i++)
        {
            hoop({18, 0, 11}, Y, Z, 6 + i * 1.2, .55, Obsidian, 4, i * .14);
            hoop({17.68, 0, 11}, Y, Z, 6 + i * 1.2, .057, Jade, 4, i * .14);
        }
    }
    if (s.level == 5)
    {
        V hub = {35.4, 0, 1.8};
        for (int rib = 0; rib < 8; rib++)
        {
            double rx = -24. + rib * 8., rz = s.floor(rx) + 12.6;
            box({rx, 0, rz}, {.72, 37., .55}, Obsidian);
            box({rx, 0, rz - .32}, {.2, 36.6, .08}, Chrome);
            box({rx, 0, rz - .41}, {.12, 35.8, .06}, rib % 2 ? accent : Gold);
            for (int side : {-1, 1})
                strut({rx, side * 17.8, rz - 2.6}, {rx, side * 14.5, rz - .2}, .22, Night);
        }
        for (int side : {-1, 1})
        {
            for (int bay = 0; bay < 7; bay++)
                for (int lane = 0; lane < 3; lane++)
                {
                    double x0 = -24. + bay * 8., ly = side * (4.2 + lane * 4.6), lift = 11.1 + lane * .75;
                    V p0 = {x0, ly, s.floor(x0) + lift}, p1 = {x0 + 8., ly, s.floor(x0 + 8.) + lift};
                    strut(p0, p1, .46 - lane * .05, Obsidian);
                    strut(p0 - Z * .28, p1 - Z * .28, .07, lane == 1 ? Gold : (lane == 2 ? Ice : accent));
                    strut(p0 - Z * .36, p1 - Z * .36, .05, Chrome);
                    if (lane >= 2)
                        continue;
                    double cy = side * (2.3 + lane * 4.4), sag = 1.15 + .32 * ((bay + lane) % 3);
                    auto cableAt = [&](double u)
                    {
                        double cx = x0 + 8. * u;
                        return V{cx, cy, s.floor(cx) + 11.4 - 4. * sag * u * (1. - u)};
                    };
                    for (int seg = 0; seg < 10; seg++)
                        strut(cableAt(seg / 10.), cableAt((seg + 1) / 10.), .055, Night);
                    for (int drop = 1; drop <= 3; drop++)
                    {
                        V low = cableAt(drop * .25);
                        strut(low, {low.x, cy, s.floor(low.x) + 12.3}, .024, Chrome);
                        box(low + Z * .06, {.16, .12, .12}, drop == 2 ? edge : Ice);
                    }
                }
            for (int idx = 0; idx < 12; idx++)
            {
                double sx = -24. + idx * 4.6, sy = side * (side > 0 ? 19.6 : 20.6), base = s.floor(sx);
                double height = 10.5 + ((idx * 7 + (side > 0 ? 3 : 1)) % 5) * 1.35;
                for (double dx : {-1.5, 1.5})
                    box({sx + dx, sy, base + height * .5}, {.42, 2.2, height}, Night);
                for (int tier = 0; tier < 6; tier++)
                {
                    if ((idx + tier) % 5 == 0)
                        continue;
                    double skew = ((idx + tier + side) % 3 - 1) * .085;
                    V shelf = {sx, sy - side * (.55 + ((idx * 3 + tier) % 4 == 0 ? .45 : 0.)),
                               base + 1.2 + tier * 1.55};
                    box(shelf, {3.1, 1.3, .22}, Obsidian, skew * .5, skew, 0);
                    box(shelf - Y * (side * .68), {2.85, .07, .1}, tier % 3 == 0 ? Chrome : Ice, 0, skew, 0);
                    if ((idx + tier) % 2 == 0)
                        box(shelf + Z * .38, {2.2, .95, .48}, Tile, skew * .4, skew, 0);
                    if (tier == 4)
                        box(shelf - Y * (side * .72) + Z * .14, {2.6, .06, .08}, side > 0 ? Rose : Gold);
                }
            }
            V roller = {34.8, side * 11.4, -3.2};
            hoop(roller, Y, Z, .75, .22, Chrome, 16);
            strut(hub + Y * (side * 9.9), roller + Z * .4, .22, Obsidian);
            box({34.8, side * 11.4, -6.4}, {.18, .9, 6.2}, Night);
            box({34.68, side * 11.4, -6.4}, {.06, .16, 6.1}, side > 0 ? Rose : Gold);
        }
        box({38.2, 0, 4.}, {1.2, 42., 28.}, Obsidian);
        for (int fin = -5; fin <= 5; fin++)
        {
            box({37.4, fin * 3.6, 4.}, {.35, .28, 26.}, Chrome);
            if (std::abs(fin) >= 4)
                box({37.1, fin * 3.6, 4.}, {.14, .18, 24.}, fin % 2 ? edge : Gold);
        }
        struct Ring
        {
            double dx, r, w;
            Skin skin;
            int n;
        };
        for (const Ring& ring : std::array<Ring, 6>{{{0, 10.2, .38, Chrome, 48},
                                                     {0, 9.5, .52, Obsidian, 48},
                                                     {.2, 8.2, .65, Night, 40},
                                                     {.2, 6.7, .55, Obsidian, 36},
                                                     {-.1, 5.1, .2, edge, 36},
                                                     {-.2, 2.3, .32, Chrome, 24}}})
            hoop(hub + X * ring.dx, Y, Z, ring.r, ring.w, ring.skin, ring.n);
        box(hub - X * .35, {1.3, 2.2, 2.2}, Gold);
        box(hub - X * 1.05, {.35, .95, .95}, Ice);
        for (int spoke = 0; spoke < 6; spoke++)
        {
            double ang = spoke * tau / 6. + .22;
            V radial = Y * cos(ang) + Z * sin(ang);
            strut(hub + radial * 2.2 - X * .15, hub + radial * 9.8 - X * .15, .36, Chrome);
            box(hub + radial * 6.2 - X * .38, {.14, .28, 1.35}, spoke % 2 ? Gold : accent, 0, 0, ang);
        }
    }
    if (s.level == 4)
    {
        // Cron regulator, aligned with the root gate. Its minute hand moves in animate().
        V hub{27, 0, 12};
        for (int i = 0; i < 6; i++)
        {
            double radius = 8.8 - i * .29;
            hoop(hub + X * (i * .08), Y, Z, radius, .30, i == 1 || i == 5 ? Gold : Chrome, 80);
        }
        for (int i = 0; i < 60; i++)
        {
            double angle = tau * i / 60;
            V radial = Y * sin(angle) + Z * cos(angle);
            strut(hub - X * .19 + radial * (i % 5 ? 7.68 : 7.27), hub - X * .19 + radial * 8.45, i % 5 ? .1 : .21,
                  Night);
            if (i % 5 == 0)
            {
                strut(hub + X * .34 + radial * 2, hub + X * .34 + radial * 7.15, .24, Chrome);
                box(hub + radial * 8.8, {.7, .56, .56}, Obsidian, 0, 0, angle);
            }
        }
        for (int i = 0; i < 5; i++)
            hoop(hub - X * .22, Y, Z, .87 + i * .29, .31, i % 2 ? Chrome : Gold, 32);
        for (int k : {-1, 1})
        {
            V base = {26., k * 7., 0};
            for (int j = 0; j < 18; j++)
                hoop(base + Z * (3.55 + .22 * j), j % 2 ? X : Y, Z, .145, .048, Chrome, 8);
            box(base + Z * 2.36, {.94, .94, 2.25}, Chrome);
            for (int j = 0; j < 4; j++)
                box(base + Z * (1.38 + j * .62), {1, 1, .09}, Gold);
            V jamb = {23., k * 2.15, 0};
            box(jamb + Z * 3.1, {1.1, .52, 6.2}, Night);
            box(jamb + Z * 3.1 - X * .58, {.1, .15, 6.2}, Gold);
            strut(jamb + Z * 6.2, V{23., 0, 8.4}, .54, Chrome);
            for (int j = 0; j < 12; j++)
            {
                V post = {j * 3. - 15, k * 4.6, 0};
                box(post + Z * .58, {.27, .35, 1.16}, Obsidian);
                box(post + Z * .68 - X * .14, {.024, .098, .69}, Gold);
                box(post + Z * .02, {2.98, .04, .03}, Gold);
            }
        }
        for (int k : {-1, 1})
            for (int n = 0; n < 18; n++)
            {
                V p = {n * 3. - 23, k * 17.5, 0};
                double h = 3 + n * 1.36;
                box(p + Z * h * .5, {2.6, 1.7, h}, Obsidian);
                for (int j = 0; j < 4; j++)
                    box(p + Z * (h - j * .25) - Y * k, {2.3, .08, .1}, Gold);
            }
    }
    for (int i = 0; i < city.cables && s.level != 4; i++)
    {
        V a = {rnd() * 54 - 27, -18., 13 + rnd() * 4}, b = {a.x + rnd() * 12 - 6, 18., 13 + rnd() * 4};
        double sag = 2 + rnd() * 5;
        auto at = [&](double t) { return a * (1 - t) + b * t - Z * (4 * t * (1 - t) * sag); };
        for (int j = 0; j < 18; j++)
            strut(at(j / 18.), at((j + 1) / 18.), .03 + rnd() * .04, Obsidian);
    }
    if (s.level == 1 || s.level == 5)
    {
        // Shuttered kiosks and CRT housings.
        for (int i = -5; i <= 5; i++)
        {
            V p = {i * 5., -17., s.floor(i * 5)};
            box(p + Z * 3, {4.9, 1, 6}, Obsidian);
            for (int j = 0; j < 23; j++)
                box(p + Z * (.12 + j * .18) + Y * .56, {4.4, .2, .14}, Chrome);
            box(p + Z * 4.5 + Y * 1.4, {5, 2.8, .25}, Chrome, 0, 0, -.13);
            box(p + Z * 4.1 + Y * 2.35, {4.4, .15, .09}, i % 2 ? Rose : Gold);
            box(p + Z * 1.1 + Y * 1.3 + X * 1.6, {1.1, 1.1, 2.2}, Night);
            box(p + Z * 1.68 + Y * 1.88 + X * 1.6, {.9, .12, .72}, Jade, 0, 0, -.1);
            for (int j = -10; j <= 10; j++)
                box(p + Z * 4.31 + X * (j * .226) + Y * 1.48, {.05, 2.6, .13}, Obsidian, 0, 0, -.13);
            for (int j = 0; j < 7; j++)
                box(p + Z * (1.82 - j * .047) + Y * 1.95 + X * 1.48, {.28 + .21 * rnd(), .02, .019}, Arc);
            // Bundles hang under the awning with independent tension and broken runs.
            for (int cable = 0; cable < 5; cable++)
            {
                const double sag = rnd() * 2 + .35;
                auto anchor = [&](double u)
                {
                    return p + X * (4.9 * u - 2.45) + Y * (2.22 + .081 * cable) +
                           Z * (4.18 - 4 * sag * u * (1 - u));
                };
                for (int j = 0; j < 14; j++)
                    strut(anchor(j / 14.), anchor((j + 1) / 14.), .022 + cable * .007, Night);
            }
        }
    }
    if (s.level == 0)
    {
        // The spawn trail is visible even before the guide calls it out.
        for (int i = -4; i < 10; i++)
        {
            for (int k : {-1, 1})
            {
                V p = {i * 2.6, k * 2.62, 0};
                box(p, {1.95, .61, .018}, Night);
                for (int j = -6; j <= 6; j++)
                    box(p + X * (j * .135) + Z * .016, {.056, .54, .032}, j % 4 ? Chrome : Mint, 0, .4);
                strut(p - Y * (k * .44), p + X * .4 - Y * (k * .81), .032, Mint);
                strut(p + X * .4 - Y * (k * .81), p + X * 1.3 - Y * (k * .81), .032, Mint);
            }
        }
    }
    if (s.level == 3)
    {
        for (int side : {-1, 1})
            for (int i = -7; i <= 7; i++)
            {
                V rack = {i * 4., side * 18.6, 0};
                box(rack + Z * 8, {3.8, 1.8, 16}, Night);
                for (int j = 0; j < 32; j++)
                {
                    V drawer = rack + Z * (.5 * j + .25) - Y * (side * .94);
                    box(drawer, {3.56, .2, .445}, Obsidian);
                    box(drawer - X * 1.29 - Y * (side * .11), {.42, .043, .074}, j % 13 ? Ice : Gold);
                    box(drawer - Y * (side * .16), {.58, .16, .048}, Chrome);
                }
            }
    }
    if (s.level == 6)
    {
        for (int side : {-1, 1})
            for (int i = -8; i <= 8; i++)
            {
                V foot = {i * 4., side * 21., -2.5};
                for (int j = 0; j < 14; j++)
                {
                    V bar = foot - Y * (side * (j * .25)) + Z * (.09 * j);
                    box(bar, {3.97, .175, .08}, j % 4 ? Gold : Crimson);
                    box(bar + Z * .15 + X * (rnd() * 3 - 1.5), {.22, .21, .26}, Obsidian);
                }
            }
        for (int i = 0; i < 9; i++)
            hoop({6, 0, .015}, X, Y, 3 + i * 1.2, .055, i % 2 ? Gold : Crimson, 48);
        for (int i = 0; i < 60; i++)
        {
            V v = dir(tau * i / 60);
            V p = V{6, 0} + v * 25;
            if (std::abs(p.y) < 17 && std::abs(p.x) < 32)
                continue;
            box(p + Z * 10, {1.3, 1.6, 45}, Night, i * tau / 60);
            for (int j = 0; j < 6; j++)
                box(p + Z * (j * 4. + 1) - v * .68, {.1, 1., 3.3}, i % 4 ? Crimson : Gold, i * tau / 60);
        }
        for (int i = 0; i < 7; i++)
            hoop({6, 0, 16. + i * 1.1}, X, Y, 11 + i, .54, i % 2 ? Night : Crimson, 48);
        for (int i = 0; i < 16; i++)
            strut({6, 0, 18}, V{6, 0, 18} + dir(tau * i / 16) * 22, .15, Crimson);
    }
}

void Geometry::daemon(const Foe& e, const Session& s)
{
    const auto& k = e.kind();
    V p = e.pos;
    double t = s.clock + e.serial * .43, r = e.rad;
    double a = atan2(s.player.y - p.y, s.player.x - p.x);
    V f = dir(a), side = dir(a + tau / 4);
    Skin hot = e.frozen > 0                                  ? Arc
               : e.confused > 0                              ? Jade
               : k == "zombie"                               ? Gold
               : k == "swarm"                                ? Rose
               : k == "node" || k == "hunter" || k == "wall" ? Ice
                                                             : Crimson;
    if (k == "black")
    {
        auto sat = [](double v) { return std::clamp(v, 0.0, 1.0); };
        double u = e.tell > 0 ? sat(1.0 - e.tell / 6.0) : 1.0;
        double reelU = sat(e.reel / 1.2);
        double ringU = sat(u / .28), plateU = sat((u - .14) / .42);
        double spikeU = sat((u - .42) / .42), legU = sat((u - .38) / .46);
        double sealU = sat((u - .74) / .26);
        double reach = 1.65, seed = e.serial * 1.6180339;
        bool exploitOn = s.exploit > 0, hitOn = e.flash > .02;

        Skin blade = hitOn ? Obsidian : Night;
        Skin plate = hitOn ? Chrome : Obsidian;
        Skin cold = (e.frozen > 0 || e.confused > 0) ? hot : (exploitOn ? Arc : Ice);
        Skin vein = hitOn || exploitOn ? Arc : Ice;

        double shudder = reelU * .09;
        V jitter =
            f * (sin(t * 47.0) * shudder) + side * (cos(t * 53.0) * shudder) + Z * (sin(t * 61.0) * shudder * .5);
        V ground{p.x, p.y, s.floor(p.x)};
        V core = p + Z * (sin(t * 1.3 + seed) * .11 - reelU * .18) + jitter;
        double sway = sin(t * .9 + seed) * .14;

        if (ringU > .05)
        {
            double ringR = reach * (.82 + .18 * ringU);
            double dashLen = (tau * ringR / 24.0) * .56 * ringU;
            if (dashLen > .03)
            {
                for (int i = 0; i < 24; ++i)
                {
                    double ang = i * (tau / 24.0) + t * .09;
                    V radial = dir(ang);
                    V mark = ground + radial * ringR;
                    mark.z = s.floor(mark.x) + .035;
                    box(mark, {dashLen, .038, .022}, cold, ang + tau / 4.0);
                    if (i % 3 == 0 && ringU > .18)
                        box(mark - radial * .16, {.14 * ringU, .035, .02}, Night, ang);
                }
            }
        }

        if (plateU > .08)
        {
            double heartS = (.26 + .04 * sin(t * 2.4)) * plateU, innerS = .56 * plateU;
            V lens = core + f * (.89 * plateU);
            box(lens, {heartS, heartS, heartS}, vein, t * .7, .62, .45);
            hoop(lens, side, Z, heartS, .034, cold, 12, t);
            for (int i : {-1, 1})
                strut(lens + side * (i * .23), lens + side * (i * .57) + Z * .19, .048, cold);
            box(core, {innerS, innerS, innerS}, Night, a + t * .25, sway, .38);
            box(core, {innerS * .92, innerS * .92, innerS * .92}, Obsidian, a - t * .2, -sway, -.35);

            double spread = .76 + (1.0 - plateU) * 1.35 + reelU * .16;
            for (int i = 0; i < 12; ++i)
            {
                double az = i * (tau / 12.0) + t * .18 + (i % 2 ? .13 : 0.0);
                double el = (i % 2 ? .42 : -.42) + sin(t * 1.1 + i) * .06;
                V nrm = dir(az, el);
                double yawP = atan2(nrm.y, nrm.x), pitchP = atan2(nrm.z, nrm.flat().len());
                double sW = .48 * plateU, sH = .64 * plateU, sT = .08 * plateU;
                if (sT > .012)
                {
                    box(core + nrm * spread, {sT, sW, sH}, blade, yawP, pitchP, sway);
                    box(core + nrm * (spread - .07), {sT * .85, sW * .76, sH * .82}, plate, yawP, pitchP, -sway);
                    if (i % 2 == 0)
                        box(core + nrm * (spread - .11), {.018, .022, sH * .88}, vein, yawP, pitchP, 0.0);
                }
            }
        }

        if (spikeU > .05)
        {
            double retract = 1.0 - .46 * reelU;
            for (int i = 0; i < 18; ++i)
            {
                double el = std::asin(std::clamp(1.0 - 2.0 * (i + .5) / 18.0, -.95, .95));
                double az = i * 2.3999632 + seed + t * .11;
                V axis = dir(az, el);
                double breath = .86 + .18 * sin(t * 1.35 + i * .71 + seed);
                double len = (1.15 + .55 * std::abs(sin(i * 1.73 + seed))) * breath * spikeU * retract;
                if (len > .08)
                {
                    double yawS = atan2(axis.y, axis.x), pitchS = atan2(axis.z, axis.flat().len());
                    double baseR = .62 * plateU, ridge = .055 * spikeU + .015;
                    box(core + axis * (baseR + len * .5), {len, .11 * spikeU + .015, .032}, blade, yawS, pitchS,
                        i * .5 + sway);
                    box(core + axis * (baseR + len * .34), {len * .68, ridge, ridge}, plate, yawS, pitchS,
                        i * .5 - sway);
                    if (i % 3 == 0)
                        box(core + axis * (baseR + len * .52), {len * .86, .016, .016}, cold, yawS, pitchS, 0.0);
                }
            }
        }

        if (legU > .05)
        {
            for (int i = 0; i < 8; ++i)
            {
                double ang = i * (tau / 8.0) + a + .22 + sin(seed + i) * .08;
                V radial = dir(ang);
                double gait = sin(t * 2.2 + i * (tau / 4.0) + seed);
                double lift = std::max(0.0, gait) * .18 * (1.0 - reelU);
                double stepOut = reach * (.96 + .05 * cos(t * 2.2 + i * (tau / 4.0)));
                V hip = core + radial * .68 - Z * .28;
                V knee = hip + (ground + radial * (reach * 1.2) + Z * (2.39 + lift * .65) - hip) * legU;
                V target = ground + radial * stepOut;
                target.z = s.floor(target.x) + .04 + lift;
                V foot = knee + (target - knee) * sat((legU - .25) / .75);
                if ((knee - hip).len() > .05)
                {
                    strut(hip, knee, .17 * legU + .015, blade);
                    strut(hip + (knee - hip) * .44, knee, .215 * legU + .02, plate);
                }
                if ((foot - knee).len() > .05)
                {
                    strut(knee, foot, .076 * legU + .015, plate);
                    strut(knee, knee + (foot - knee) * .54, .135 * legU + .015, blade);
                    strut(knee + radial * .12, knee + (foot - knee) * .31, .042, Chrome);
                }
                box(knee, {.14 * legU + .02, .09 * legU + .02, .22 * legU + .02}, blade, ang, .35);
                if (legU > .55)
                    box(foot, {.07, .07, .12 * legU}, cold, ang);
            }
        }

        if (sealU > .05)
        {
            double sealR = (1.12 + .06 * sin(t * 1.9)) * (.72 + .28 * sealU);
            for (int si = 0; si < 2; ++si)
            {
                bool intact = si < e.seals;
                bool flicker = !intact && reelU > .05 && sin(t * 38.0 + si * 2.3) > .15;
                if (!intact && !flicker)
                    continue;
                double tilt = (si == 0 ? .58 : -.58) + sway * .5;
                double spin = t * (si == 0 ? .55 : -.65) + si * 1.2;
                V uAxis = (f * cos(tilt) + Z * sin(tilt)).unit();
                V vRaw = (side * cos(tilt * .6) - Z * sin(tilt * .6)).unit();
                V vAxis = (vRaw - uAxis * vRaw.dot(uAxis)).unit();
                Skin sealSkin = intact ? (exploitOn ? Arc : Ice) : Glass;
                hoop(core, uAxis, vAxis, sealR, intact ? (exploitOn ? .042 : .026) : .018, sealSkin,
                     intact ? 20 : 10, spin);
                if (intact && exploitOn)
                {
                    for (int j = 0; j < 4; ++j)
                    {
                        double ja = spin + j * (tau / 4.0);
                        box(core + (uAxis * cos(ja) + vAxis * sin(ja)) * sealR, {.09, .09, .09}, Arc, ja, tilt);
                    }
                }
            }
        }
        return;
    }
    if (k == "shell" || k == "core" || k == "parent")
    {
        auto core = k == "core" ? Jade : Crimson;
        if (k == "shell")
        {
            // Three counter-rotating cubic cages around PID 6666.
            for (int layer = 0; layer < 3; layer++)
            {
                double spin = t * (layer == 1 ? -.27 : .17) + .67 * layer;
                V u = dir(spin), v = dir(spin + tau / 4);
                double tilt = sin(t * .4 + layer) * .7;
                V axes[] = {u, v * cos(tilt) + Z * sin(tilt), Z * cos(tilt) - v * sin(tilt)};
                double extent = r * (.81 + layer * .32);
                for (int m = 0; m < 3; m++)
                    for (int j : {-1, 1})
                        for (int n : {-1, 1})
                        {
                            V center = axes[(m + 1) % 3] * (extent * j) + axes[(m + 2) % 3] * (extent * n);
                            V arm = axes[m] * extent;
                            strut(p + center - arm, p + center + arm, .235, Night);
                            strut(p + center * 1.06 - arm, p + center * 1.06 + arm, .052,
                                  layer == 1 ? Gold : Crimson);
                            for (int h : {-1, 1})
                                strut(p + center + arm * (h * .72), p + center + arm * h, .38, Chrome);
                        }
            }
            for (int i = 0; i < 380; i++)
            {
                double h = fmod(i * 1.252 + t * (1 + i % 4), 16.) - 7.;
                V shard = p + dir(i * 2.4 + t * .17) * (4.2 + i % 11 * .29) + Z * h;
                double size = .024 + .016 * (i % 5);
                box(shard, {size, size, size}, i % 9 ? Crimson : Gold, t + i, i);
            }
            for (int j = -12; j < 12; j++)
            {
                auto tilde = [&](int b)
                { return p + f * 5.3 + side * (b * .11) + Z * (2.6 + .31 * sin(b * .25)); };
                strut(tilde(j), tilde(j + 1), .15, Crimson);
            }
        }
        box(p, {r * .68, r * .68, r * .68}, core, t, .77, t * .4);
        for (int j = 0; j < 13; j++)
        {
            V axis = dir(j * tau / 13 + t * .25);
            hoop(p, axis, Z, r * (.67 + .04 * cos(t + j)), .065, j % 3 ? Obsidian : core, 4, j * .2 + t * .16);
        }
        for (int i = 0; i < 5; i++)
        {
            double spin = t * (i % 2 ? .33 : -.22);
            V normal = dir(i * 1.3 + t * .4);
            hoop(p, normal, Z, r * (.9 + i * .2), .115, i % 2 ? Gold : Chrome, 4, spin);
            hoop(p, normal, Z, r * (.87 + i * .2), .035, core, 4, spin);
        }
        for (int i = 0; i < 28; i++)
        {
            V offset = dir(i * 2.4 + t * .16, asin((i + .5) / 14 - 1));
            box(p + offset * (r * 1.44), {.22 * r, .39 * r, .14 * r}, Obsidian, i + t * .18, i * .28);
        }
        return;
    }
    if (k == "wall")
    {
        for (int j = -16; j <= 16; j++)
        {
            V q = p + Y * j;
            box(q, {.58, .94, 4.8 + .25 * cos(j)}, Glass, 0, .07 * cos(j));
            box(q - X * .32, {.07, .055, 4.5}, Ice);
            if (j % 4 == 0)
                box(q - X * .4, {.08, .8, .12}, Gold);
            for (int n = 0; n < 3; n++)
            {
                double slope = .2 * sin(j * 2.6 + n);
                V facet = q - X * .43 + Y * (n * .28 - .29);
                box(facet, {.17, .27, 4.4 + .47 * sin(n * 3.7 + j)}, Glass, 0, slope, .13);
                box(facet - X * .105, {.023, .034, 4.4}, n == 1 ? Arc : Ice, 0, slope, .13);
            }
        }
        sign(p - X * .52 + Z * 3.25, 0, "DENIED", .147, Gold);
        return;
    }
    if (k == "node" || k == "hunter")
    {
        for (int i = 0; i < 10; i++)
        {
            double b = i * tau / 10 + t * .6;
            V v = side * cos(b) + Z * sin(b);
            strut(p + v * r * .35, p + v * r * 1.45 - f * .56, .18, i % 2 ? hot : Chrome);
        }
        box(p, {r, r, r}, Glass, a, .72, t);
        strut(p + f * r * .7 - side * .5, p + f * r * .7 + side * .5, .047, Arc);
        return;
    }
    const double tell = std::clamp(1 - e.attack / .56, 0., 1.);
    if (k == "zombie")
    {
        p.z += .09 * sin(t * 1.8);
        for (int j = -4; j <= 4; j++)
        {
            double h = .217 * j;
            V layer = p + Z * h - f * (h * h * .3);
            box(layer, {.96, .83 - .32 * h, .189}, Obsidian, a + .041 * j, .04 * j, .18);
            box(layer + f * .49, {.026, .61 - .32 * h, .035}, hot, a + .041 * j, .04 * j, .18);
            box(layer - side * .59 - f * .22, {.47, .28, .22}, Chrome, a, .08 * j, .31);
        }
        V muzzle = p + side * .67 + Z * (tell * .35);
        strut(muzzle - f * .37, muzzle + f * .75, .43, Night);
        for (int i = 0; i < 7; i++)
            hoop(muzzle + f * (.044 + i * .121), side, Z, .285, .058,
                 (i + 1) <= tell * 7 ? Arc
                 : i == 6            ? Gold
                                     : Chrome,
                 8);
        for (int j = 0; j < 17; j++)
        {
            V chip = p - side * (.74 + .18 * sin(j + t)) + Z * (fmod(j * .457 + t, 1.88) - 1.);
            box(chip, {.089, .089, .089}, j % 4 ? Night : Gold, j + t, t);
        }
        return;
    }
    if (k == "rogue")
    {
        p.z += .26 * tell;
        V prev = p - f * .29;
        for (int i = 0; i < 10; i++)
        {
            double v = i / 9.;
            V q =
                p - f * (.49 + sin(v * 3.8) * .91) + Z * (v * (1.09 + tell * .48)) + side * (sin(t * 3) * v * .29);
            strut(prev, q, .225 - .099 * v, Obsidian);
            box(q, {.22, .235, .18}, Chrome, a, v * 2);
            strut(prev + Z * .122, q + Z * .122, .035, hot);
            prev = q;
        }
        strut(prev, prev + f * .36 - Z * .33, .09, Crimson);
        for (int i = -3; i <= 3; i++)
            box(p + f * .54 + Z * .12 + side * (i * .06), {.21, .038, .055 + .13 * tell}, hot, a);
    }
    if (k == "swarm")
        for (int i = 0; i < 6; i++)
        {
            double b = i * tau / 6 + t * 1.3;
            V mid = p + (side * cos(b) + Z * sin(b)) * (.89 - .37 * tell) + f * (.22 * sin(3 * b));
            for (int j : {-1, 1})
            {
                strut(mid + f * .24, mid + side * (j * .23) - f * .11, .084, Obsidian);
                strut(mid + f * .24 + Z * .044, mid + side * (j * .23) - f * .11 + Z * .044, .022, Rose);
            }
            box(mid, {.16, .15, .11}, Rose, a, b);
        }
    // Split carapace and articulated strides.
    box(p, {.66 * r, .49 * r, .62 * r}, hot, a, .75);
    for (int j : {-1, 1})
    {
        V out = side * j;
        for (int n = 0; n < 4; n++)
        {
            V root = p + f * (.61 * r) - Z * (.31 * r) + out * (.045 * r);
            V tip = p + f * ((.43 - n * .17) * r) + out * ((.53 + n * .11) * r) + Z * ((.41 + n * .12) * r);
            strut(root - f * (n * .17), tip, .14 * r, Obsidian);
            strut(root - f * (n * .17) + Z * .057, tip + Z * .057, .026 * r, hot);
        }
        for (int n = 0; n < 3; n++)
        {
            V q = p + out * (.32 * r) + f * ((.38 - .3 * n) * r);
            box(q, {.5 * r, .4 * r, (k == "zombie" ? 1.72 : .94) * r}, Obsidian, a + .26 * j, .52 - n * .25,
                .31 * j);
            strut(q + f * r * .26, q + out * r * .29 - Z * r * .45, .031, hot);
        }
        if (k == "swarm")
        {
            strut(p, p + out * 1.1 - f * .56 + Z * (sin(t * 11) * .31), .16, Chrome);
            strut(p + f * .12, p + out * 1.1 - f * .56 + Z * (sin(t * 11) * .31), .045, hot);
        }
        else if (k == "rogue")
        {
            for (int leg : {-1, 1})
            {
                double gait = sin(t * 8 + leg * j * 1.57);
                V hip = p + out * .38 + f * (leg * .35);
                V joint = hip + out * .52 + Z * .28 + f * (gait * .31);
                V foot = joint + f * (leg * .46 + gait * .19) - Z * (r + .54 - std::max(0., gait) * .34);
                strut(hip, joint, .28, Chrome);
                strut(joint, foot, .17, Obsidian);
                strut(hip + Z * .18, joint + Z * .33 + out * .27, .15, Obsidian);
                strut(joint + out * .12, (joint + foot) * .5 + out * .14, .21, Chrome);
                for (int digit : {-1, 1})
                    strut(foot + Z * .16, foot + f * .21 + out * (.095 * digit) - Z * .04, .055, Obsidian);
                strut(joint + f * .095, foot + f * .095, .026, hot);
            }
        }
        else
            strut(p + out * .41 + Z * .45, p - Z * .96, .18, Chrome);
    }
}
}
