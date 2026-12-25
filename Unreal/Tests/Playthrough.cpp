#include "Playthrough.h"
#include <iostream>
using namespace sk;

int main()
{
    Session s;
    Playthrough run;
    s.begin(0);
    for (;;)
    {
        int step = -1;
        Playthrough::Result result;
        do
        {
            if (step != s.step && s.step >= 0 && s.step < int(s.mission().goals.size()))
            {
                step = s.step;
                std::cout << " " << s.goal().id;
            }
            result = run.advance(s);
        } while (result == Playthrough::Result::Playing);
        std::cout << "\n" << s.mission().id << " " << s.clock << " s, " << s.kills << " kills, "
                  << s.health << " HP\n";
        if (result == Playthrough::Result::Failed)
        {
            std::cerr << "STOP at step " << s.step << " tick " << run.ticks << " progress " << s.progress
                      << " x " << s.player.x << " y " << s.player.y << "\n";
            for (const auto& e : s.enemies)
                std::cerr << " " << e.wave->id << "(" << e.hp << ")";
            return 1;
        }
        if (result == Playthrough::Result::Passed)
        {
            std::cout << run.objectives << " objectives, " << run.kills << " kills\n";
            return 0;
        }
        s.begin(s.level + 1);
    }
}
