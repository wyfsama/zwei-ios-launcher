// SPDX-License-Identifier: GPL-2.0-or-later
// Local inventory touch integration, 2026-12-26.
#pragma once
#include <cstdint>

namespace zwei {
struct InventoryFrame {
    const uint8_t *rgb;
    unsigned stride; // pixels, top-down RGB888 at PSP resolution
    const uint8_t *at(int x,int y) const { return rgb+3*(y*stride+x); }

    bool grid(int top) const {
        int matching=0;
        for (int i=0;i<12;i++) {
            int hits=0;
            for (int y=top+3;y<top+13;y++) {
                auto p=at(280+16*i,y);
                if (p[0]>110 && p[0]>p[2]+24 && p[1]>p[2]+12) ++hits;
            }
            if (hits>=6) ++matching;
        }
        return matching>=9;
    }
    int page() const {
        constexpr int centers[]={186,207,224,248};
        int found=-1;
        for (int i=0;i<4;i++) {
            int hits=0;
            for (int dx=-4;dx<=4;dx++) {
                for (int y=73;y<=75;y++) {
                    auto p=at(centers[i]+dx,y);
                    if (p[0]>120 && p[0]>p[1]+15 && p[1]>p[2]+12) { ++hits; break; }
                }
            }
            if (hits<7) continue;
            if (found>=0) return -1;
            found=i;
        }
        return found;
    }
    int cursor(int top) const {
        int found=-1;
        for (int i=0;i<12;i++) {
            int base=280+i*16, glove=0,cuff=0;
            for (int y=top+6;y<=top+13;y++) for (int x=base+3;x<=base+13;x++) {
                auto p=at(x,y);
                if (p[0]>160 && p[2]>180 && p[2]>p[1]+13 && p[0]>p[1]+3) ++glove;
            }
            for (int y=top+13;y<=top+17;y++) for (int x=base+7;x<=base+15;x++) {
                auto p=at(x,y);
                if (p[0]>100 && p[0]>p[1]*2 && p[0]>p[2]*1.65) ++cuff;
            }
            if (glove<9 || cuff<6) continue;
            if (found>=0) return -1;
            found=i;
        }
        return found;
    }
};
}
