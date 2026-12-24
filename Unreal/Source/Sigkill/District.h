#pragma once
#include "Session.h"
namespace sk
{
enum Skin
{
    Obsidian,
    Chrome,
    Glass,
    Tile,
    Mint,
    Jade,
    Rose,
    Crimson,
    Gold,
    Ice,
    Arc,
    Night,
    Count
};
struct Piece
{
    V p, size;
    Skin skin;
    double yaw = 0, pitch = 0, roll = 0;
};
struct Opening
{
    static constexpr double FireFrom = 104, FireBy = 107.2, End = 118;
    V eye;
    double yaw, pitch;
    static Opening camera(double seconds);
    static bool fire(double seconds, bool pressed)
    {
        return seconds >= FireBy || (seconds >= FireFrom && pressed);
    }
};
struct Geometry
{
    List<Piece> parts;
    void box(V p, V size, Skin skin, double yaw = 0, double pitch = 0, double roll = 0)
    {
        parts.push_back({p, size, skin, yaw, pitch, roll});
    }
    void strut(V a, V b, double d, Skin skin)
    {
        V v = b - a;
        box((a + b) * .5, {v.len(), d, d}, skin, atan2(v.y, v.x), atan2(v.z, v.flat().len()));
    }
    void hoop(V p, V a, V b, double r, double width, Skin skin, int n = 32, double spin = 0);
    void district(const Session& s);
    void shaft();
    void copy(double t);
    static void pose(Session& s, int index);
    void sign(V p, double yaw, const Str& text, double pixel, Skin color);
    void animate(const Session& s, double intro, bool shot);
    void daemon(const Foe& e, const Session& s);
};
}
