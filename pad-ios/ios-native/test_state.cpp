#include "XXQPadState.h"
#include <cassert>
#include <iostream>
int main(){
 XXQPadState s; using namespace std::chrono;
 auto now=XXQPadState::Clock::now();
 assert(s.join(0,"token-p1",now)); assert(s.join(1,"token-p2",now));assert(!s.join(0,"other",now));
 assert(!s.update(0,"token-p2",16,{0,0,0,0},now));
 assert(s.update(0,"token-p1",1024,{.5f,-.5f,0,0},now));
 assert(s.update(1,"token-p2",512,{0,0,.7f,1},now));
 auto a=s.snapshot(now);assert(a[0].active&&a[1].active&&a[0].buttons==1024&&a[1].buttons==512&&a[0].axes[1]==-.5f);
 assert(!s.snapshot(now+milliseconds(700))[0].active);
 assert(!s.join(0,"replacement",now+milliseconds(700)));
 assert(s.join(0,"replacement",now+seconds(4)));
 assert(!s.update(0,"token-p1",1,{0,0,0,0},now+seconds(4)));
 assert(s.leave(0,"replacement"));assert(!s.snapshot(now+seconds(4))[0].active);
 s.reset();assert(!s.snapshot()[1].active);
 std::cout<<"PASS: independent P1/P2, token isolation, slot lease, input timeout and neutral reset\n";
}
