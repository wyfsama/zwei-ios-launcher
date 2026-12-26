// SPDX-License-Identifier: GPL-2.0-or-later
#include "TouchModel.hpp"
#include <cassert>
#include <iostream>
using namespace zwei;
int main() {
    Rect viewport{237,0,2080,1179};
    auto tab=inventoryTarget(viewport,{1205,364},true);
    assert(tab && tab->row==InventoryRow::Tabs && tab->index==2);
    auto food=inventoryTarget(viewport,{1477,329},true);
    assert(food && food->row==InventoryRow::Slots && food->index==0);
    auto lastFood=inventoryTarget(viewport,{2250,1133},false);
    assert(lastFood && lastFood->index==11);
    assert(!inventoryTarget(viewport,{1477,329},false));
    assert(!inventoryTarget(viewport,{230,330},true));
    TouchModel m;
    auto center=[&](Action action) {
        auto box=m.buttonRegion(action);
        return Vec{box.x+box.w/2,box.y+box.h/2};
    };
    assert(m.begin(1,{.22,.65})); m.move(1,{.4,.65});
    assert(m.output().stick.x>.99);
    assert(m.begin(2,center(Action::Attack))); assert(m.output().down(Action::Attack));
    assert(m.output().stick.x>.99); // Movement and attack concurrent.
    assert(m.begin(3,center(Action::Skill))); assert(m.output().down(Action::Skill));
    m.end(2); assert(!m.output().down(Action::Attack) && m.output().down(Action::Skill));
    m.cancel(1); assert(m.output().stick.x==0 && m.output().stick.y==0);
    m.releaseAll(); assert(!m.output().down(Action::Skill));
    // Two fingers on same button: releasing one cannot release the other.
    assert(m.begin(4,center(Action::Attack))); assert(m.begin(5,center(Action::Attack)));
    m.end(4); assert(m.output().down(Action::Attack)); m.end(5); assert(!m.output().down(Action::Attack));
    // Ownership prevents second movement finger from stealing joystick.
    assert(m.begin(6,{.22,.65})); assert(!m.begin(7,{.28,.65}));
    m.move(6,{.225,.65}); assert(m.output().stick.x==0); // Deadzone.
    m.move(6,{.22,-1}); assert(m.output().stick.y<=-.99);
    m.setMenuMode(true); assert(m.output().stick.y==0 && !m.begin(8,center(Action::Attack)));
    assert(m.begin(9,center(Action::Menu))); assert(m.output().down(Action::Menu));
    m.setMenuMode(false); assert(!m.output().down(Action::Menu));
    assert(!m.begin(10,{.5,.1})); assert(!m.begin(11,{NAN,.6}));
    // 800x340 is representative of a wide safe area, not device measurements.
    m.resize(800,340);
    assert(m.begin(12,{.2,.65}));
    m.move(12,{.2+20.0/800,.65}); double horizontal=m.output().stick.x;
    m.move(12,{.2,.65+20.0/340}); double vertical=m.output().stick.y;
    assert(std::abs(horizontal-vertical)<1e-10);
    assert(horizontal>0 && horizontal<1);
    m.resize(340,800); assert(m.output().stick.x==0 && m.output().stick.y==0);
    assert(!m.canStartAt({.5,.1}));
    assert(m.canStartAt(center(Action::Attack)));
    m.setMenuMode(true); assert(!m.canStartAt(center(Action::Attack)) && m.canStartAt(center(Action::Menu)));
    // Item bar maps to the fitted PSP frame, not the full wide display.
    auto bar=itemBarRegion(1540,710);
    assert(bar.x>835 && bar.x<850 && bar.y>650 && bar.y<660);
    assert(bar.contains({1000,680}) && !bar.contains({1400,640}));
    auto narrower=itemBarRegion(480,272);
    assert(narrower.contains({350,260}) && !narrower.contains({200,260}));
    assert(itemBarRegion(0,272).w==0);
    assert(classifyItemGesture({100,100},{100,100},28)==ItemGesture::ShowMenu);
    assert(classifyItemGesture({100,100},{130,100},28)==ItemGesture::Next);
    assert(classifyItemGesture({100,100},{70,100},28)==ItemGesture::Previous);
    assert(classifyItemGesture({100,100},{100,150},28)==ItemGesture::None);
    assert(classifyItemGesture({100,100},{NAN,100},28)==ItemGesture::None);
    assert(classifyItemGesture({100,100},{110,100},28)==ItemGesture::ShowMenu);
    assert(classifyItemGesture({100,100},{111,100},28)==ItemGesture::None);
    std::cout << "PASS: item bar geometry, tap/swipe, vertical and invalid inputs\n";
    std::cout << "PASS: joystick, simultaneous actions, cancellation, reference ownership, deadzone, clamping, state transitions and invalid input\n";
}
