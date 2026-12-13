// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once
#include <array>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <mutex>
#include <string>

class XXQPadState {
public:
    using Clock = std::chrono::steady_clock;
    struct Input { unsigned buttons=0; std::array<float,4> axes{}; bool active=false; };
private:
    struct Slot { std::string token; Input input; Clock::time_point seen{}; };
    std::mutex mutex_;
    std::array<Slot,2> slots_{};
    static bool lease(const Slot& s, Clock::time_point now) {
        return !s.token.empty() && now-s.seen < std::chrono::seconds(3);
    }
public:
    bool join(int i,const std::string& token,Clock::time_point now=Clock::now()) {
        std::lock_guard<std::mutex> lock(mutex_);
        if(i<0||i>1||token.empty()||lease(slots_[i],now)) return false;
        slots_[i]={token,Input{},now}; slots_[i].input.active=true; return true;
    }
    bool update(int i,const std::string& token,unsigned buttons,std::array<float,4> axes,Clock::time_point now=Clock::now()) {
        std::lock_guard<std::mutex> lock(mutex_);
        if(i<0||i>1||buttons>65535) return false;
        auto& s=slots_[i];
        if(!lease(s,now)||s.token!=token) return false;
        for(auto& x:axes) { if(!std::isfinite(x)) return false; x=std::clamp(x,-1.f,1.f); }
        s.input={buttons,axes,true}; s.seen=now; return true;
    }
    bool authorized(int i,const std::string& token,Clock::time_point now=Clock::now()) {
        std::lock_guard<std::mutex> lock(mutex_);
        return i>=0 && i<2 && lease(slots_[i],now) && slots_[i].token==token;
    }
    bool leave(int i,const std::string& token) {
        std::lock_guard<std::mutex> lock(mutex_);
        if(i<0||i>1||token.empty()||slots_[i].token!=token) return false;
        slots_[i]={}; return true;
    }
    std::array<Input,2> snapshot(Clock::time_point now=Clock::now()) {
        std::lock_guard<std::mutex> lock(mutex_);
        std::array<Input,2> out{};
        for(int i=0;i<2;i++) {
            auto& s=slots_[i];
            if(!lease(s,now)) s={};
            else if(now-s.seen < std::chrono::milliseconds(650)) out[i]=s.input;
        }
        return out;
    }
    void reset() { std::lock_guard<std::mutex> lock(mutex_); slots_={}; }
};
