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
                    box(p + X * (slat * .15 - .4) + Z * ((slat * .15 - .4) * dh), {.064, .5, .014}, Night, 0, tilt);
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
    if (s.level == 4)
    {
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
    for (int i = 0; i < city.cables; i++)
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
               : k == "black"                                ? Night
                                                             : Crimson;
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
    if (k == "node" || k == "hunter" || k == "black")
    {
        for (int i = 0; i < 10; i++)
        {
            double b = i * tau / 10 + t * .6;
            V v = side * cos(b) + Z * sin(b);
            strut(p + v * r * .35, p + v * r * 1.45 - f * .56, .18, i % 2 ? hot : Chrome);
        }
        box(p, {r, r, r}, k == "black" ? Night : Glass, a, .72, t);
        strut(p + f * r * .7 - side * .5, p + f * r * .7 + side * .5, .047, k == "black" ? Crimson : Arc);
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
