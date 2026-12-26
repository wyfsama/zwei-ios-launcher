// SPDX-License-Identifier: GPL-2.0-or-later
// Included in Core/Screenshot.cpp at the display readback hook, 2026-12-26.
#include "ios/ZweiTouch/ios/InventoryFrame.hpp"
#include "Core/HLE/sceCtrl.h"
#include <chrono>
#include <mutex>

namespace {
using Clock=std::chrono::steady_clock;
std::mutex inventoryMutex;
struct Tap { bool upper,tab; int index; };
struct Navigation {
    Tap target{};
    bool pending=false;
    int last=-1, attempts=0, steps=0;
    Clock::time_point next{}, deadline{};
} nav;
struct Selection {
    Tap target{};
    bool valid=false;
    Clock::time_point expires{};
} selected;
}
void ZweiCancelInventory() {
    std::lock_guard<std::mutex> lock(inventoryMutex);
    nav={}; selected={};
}
void ZweiInventoryTap(bool upper,bool tab,int index) {
    std::lock_guard<std::mutex> lock(inventoryMutex);
    nav={};
    nav.target={upper,tab,index};
    nav.pending=true;
    nav.deadline=Clock::now()+std::chrono::seconds(5);
}
static bool ZweiProcessInventory() {
    std::lock_guard<std::mutex> lock(inventoryMutex);
    const auto now=Clock::now();
    if (!nav.pending || now<nav.next) return false;
    if (now>nav.deadline || !gpu || GetUIState()!=UISTATE_INGAME ||
        __CtrlIsGameInputBlocked() || g_paramSFO.GetValueString("DISC_ID")!="ULJM05392") {
        nav={}; selected={}; return false;
    }
    const auto stop=[](const char *message) {
        nav.pending=false; selected.valid=false;
        g_OSD.Show(OSDType::MESSAGE_INFO,message,2.0f,"zwei_inventory");
    };
    GPUDebugBuffer buf;
    if (!gpu->GetCurrentFramebuffer(buf,GPU_DBG_FRAMEBUF_DISPLAY,1)) {
        stop("暂时无法读取物品栏"); return true;
    }
    u32 w=480,h=272;
    u8 *temp=nullptr;
    const u8 *rgb=ConvertBufferToScreenshot(buf,false,temp,w,h);
    std::unique_ptr<u8[]> owner(temp);
    if (!rgb || w!=480 || h!=272) { stop("未识别游戏画面"); return true; }
    zwei::InventoryFrame frame{rgb,temp?w:buf.GetStride()};
    auto target=nav.target;
    int top=target.upper?69:252;
    if (!frame.grid(top)) { stop("未识别物品栏"); return true; }
    int current=target.tab?frame.page():frame.cursor(top);
    // The inventory opens on Status without an item cursor. Navigate to Item
    // first, then require the actual item cursor before sending item commands.
    bool seekPage=target.tab;
    int goal=target.index;
    if (current<0 && target.upper && !target.tab) {
        current=frame.page();
        if (current>=0 && current!=1) { seekPage=true; goal=1; }
        else current=-1;
    }
    if (current<0) { stop("未识别当前选择，请查看游戏光标"); return true; }
    if (current==goal) {
        nav.pending=false;
        if (target.tab) { selected.valid=false; return true; }
        if (selected.valid && selected.target.index==goal && selected.target.upper==target.upper && now<selected.expires) {
            selected.valid=false;
            __CtrlPressFor(target.upper?CTRL_CIRCLE:CTRL_TRIANGLE,3);
        } else {
            selected={target,true,now+std::chrono::seconds(5)};
            g_OSD.Show(OSDType::MESSAGE_INFO,"已选中，再点同一格确认",2.0f,"zwei_inventory");
        }
        return true;
    }
    selected.valid=false;
    const int observed=current+(seekPage?16:0);
    if (observed==nav.last) {
        if (++nav.attempts>=4) stop("游戏光标未移动");
    } else {
        if (++nav.steps>15) { stop("未到达所选位置"); return true; }
        nav.last=observed; nav.attempts=0;
        const bool forward=goal>current;
        const u32 key=(seekPage || !target.upper)
            ? (forward?CTRL_RTRIGGER:CTRL_LTRIGGER) : (forward?CTRL_RIGHT:CTRL_LEFT);
        __CtrlPressFor(key,3);
    }
    nav.next=now+std::chrono::milliseconds(140);
    return true;
}
