// SPDX-License-Identifier: GPL-3.0-or-later
#import "ARMSX2Bridge.h"
#import <UIKit/UIKit.h>
#import <ReplayKit/ReplayKit.h>
#import <CoreImage/CoreImage.h>
#import <ImageIO/ImageIO.h>
#import <AudioToolbox/AudioToolbox.h>
#include <cstring>
#include <deque>
#include "pcsx2/Host.h"
#include "pcsx2/VMManager.h"
void ARMSX2ApplyIOSMultitapConfig(const char* reason);
#include "XXQPadState.h"
#include "XXQPadWeb.h"
#include "pcsx2/SIO/Pad/Pad.h"
#include "pcsx2/SIO/Pad/PadDualshock2.h"
#include <arpa/inet.h>
#include <ifaddrs.h>
#include <net/if.h>
#include <sys/socket.h>
#include <poll.h>
#include <fcntl.h>
#include <unistd.h>
#include <atomic>
#include <thread>
#include <vector>
#include <string>
#include <cerrno>
#include <cstdlib>
#include <cctype>

namespace {
XXQPadState state;
std::atomic<bool> running{false};
std::thread& worker = *new std::thread;
std::string address, pin;
int listenFd=-1;
constexpr int port=8092;
using Clock=XXQPadState::Clock;
std::mutex frameMutex;
std::string latestFrame;
std::atomic<unsigned> captureEpoch{0};
std::atomic<bool> captureEnabled{false};
std::mutex audioMutex;
std::deque<int16_t> audioSamples;
uint64_t audioCursor=0;
constexpr unsigned audioRate=24000;
void captureAudio(CMSampleBufferRef buffer,unsigned generation) {
    auto format=CMSampleBufferGetFormatDescription(buffer);
    const auto* asbd=format?CMAudioFormatDescriptionGetStreamBasicDescription(format):nullptr;
    if(!asbd || asbd->mFormatID!=kAudioFormatLinearPCM || asbd->mSampleRate<8000 || asbd->mSampleRate>192000 || asbd->mChannelsPerFrame<1 || asbd->mChannelsPerFrame>8)return;
    const bool floating=(asbd->mFormatFlags&kAudioFormatFlagIsFloat)!=0;
    if((asbd->mFormatFlags&kAudioFormatFlagIsBigEndian) || (floating?asbd->mBitsPerChannel!=32:asbd->mBitsPerChannel!=16 || !(asbd->mFormatFlags&kAudioFormatFlagIsSignedInteger)))return;
    size_t needed=0;
    CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(buffer,&needed,nullptr,0,nullptr,nullptr,0,nullptr);
    if(!needed || needed>4096)return;
    std::vector<uint64_t> storage((needed+7)/8);
    auto* list=reinterpret_cast<AudioBufferList*>(storage.data());
    CMBlockBufferRef backing=nullptr;
    if(CMSampleBufferGetAudioBufferListWithRetainedBlockBuffer(buffer,nullptr,list,needed,kCFAllocatorDefault,kCFAllocatorDefault,0,&backing)!=noErr){if(backing)CFRelease(backing);return;}
    const auto frames=CMSampleBufferGetNumSamples(buffer);
    const size_t bytes=floating?4:2;
    std::vector<int16_t> pcm;
    if(frames>0 && frames<20000 && list->mNumberBuffers>0 && list->mNumberBuffers<=8){
        const size_t count=(size_t)std::round(frames*audioRate/asbd->mSampleRate);
        pcm.reserve(count);
        for(size_t j=0;j<count;j++){
            size_t frame=std::min((size_t)frames-1,(size_t)(j*asbd->mSampleRate/audioRate));
            float mix=0; unsigned channels=0;
            for(unsigned k=0;k<list->mNumberBuffers;k++){
                auto& b=list->mBuffers[k];
                if(!b.mData || !b.mNumberChannels || b.mNumberChannels>8)continue;
                for(unsigned ch=0;ch<b.mNumberChannels;ch++){
                    size_t pos=(frame*b.mNumberChannels+ch)*bytes;
                    if(pos+bytes>b.mDataByteSize)continue;
                    const char* src=(const char*)b.mData+pos;
                    if(floating){float v;std::memcpy(&v,src,4);if(std::isfinite(v))mix+=v;}
                    else{int16_t v;std::memcpy(&v,src,2);mix+=v/32768.f;}
                    ++channels;
                }
            }
            pcm.push_back((int16_t)(std::clamp(channels?mix/channels:0.f,-1.f,1.f)*32767.f));
        }
    }
    if(backing)CFRelease(backing);
    std::lock_guard<std::mutex> lock(audioMutex);
    // Generation is checked in the capture callback before and after conversion.
    if(!captureEnabled.load() || captureEpoch.load()!=generation)return;
    for(auto sample:pcm)audioSamples.push_back(sample);
    audioCursor+=pcm.size();
    while(audioSamples.size()>audioRate)audioSamples.pop_front();
}
std::atomic<bool> capturePending{false};
std::atomic<int> captureWidth{640};
std::atomic<int64_t> lastCaptureMs{0};
NSString* captureStatus=@"Video off"; // main queue only
void stopCapture() {
    const bool owned=captureEnabled.exchange(false)||capturePending.load();
    ++captureEpoch;
    { std::lock_guard<std::mutex> lock(frameMutex); latestFrame.clear(); }
    { std::lock_guard<std::mutex> lock(audioMutex); audioSamples.clear(); }
    captureStatus=@"Video off";
    if(owned && RPScreenRecorder.sharedRecorder.isRecording)
        [RPScreenRecorder.sharedRecorder stopCaptureWithHandler:^(NSError* error) {
            capturePending=false;
        }];
}
void startCapture() {
    if(capturePending.exchange(true)) return;
    RPScreenRecorder* recorder=RPScreenRecorder.sharedRecorder;
    if(!recorder.isAvailable || recorder.isRecording) {
        captureStatus=@"Screen capture unavailable or busy";
        capturePending=false; return;
    }
    const unsigned generation=++captureEpoch;
    captureStatus=@"Waiting for screen-sharing permission";
    captureEnabled=true; lastCaptureMs=0;
    recorder.microphoneEnabled=NO;
    CIContext* context=[CIContext contextWithOptions:@{kCIContextCacheIntermediates:@NO}];
    [recorder startCaptureWithHandler:^(CMSampleBufferRef buffer,RPSampleBufferType type,NSError* error) {
        @autoreleasepool {
            if(error || !captureEnabled.load() || captureEpoch.load()!=generation) return;
            if(type==RPSampleBufferTypeAudioApp){captureAudio(buffer,generation);return;}
            if(type!=RPSampleBufferTypeVideo)return;
            int64_t now=std::chrono::duration_cast<std::chrono::milliseconds>(Clock::now().time_since_epoch()).count();
            auto prev=lastCaptureMs.load();
            if(now-prev<80 || !lastCaptureMs.compare_exchange_strong(prev,now))return;
            CVImageBufferRef pixels=CMSampleBufferGetImageBuffer(buffer);
            if(!pixels)return;
            CIImage* image=[CIImage imageWithCVPixelBuffer:pixels];
            CGRect ext=image.extent;
            if(ext.size.width<1 || ext.size.height<1)return;
            CGFloat scale=std::min(1.0,(double)captureWidth.load()/std::max(ext.size.width,ext.size.height));
            image=[image imageByApplyingTransform:CGAffineTransformMakeScale(scale,scale)];
            CGColorSpaceRef colors=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
            NSData* jpeg=[context JPEGRepresentationOfImage:image colorSpace:colors options:@{(__bridge NSString*)kCGImageDestinationLossyCompressionQuality:@0.55}];
            CGColorSpaceRelease(colors);
            if(!jpeg || jpeg.length>250000)return;
            std::lock_guard<std::mutex> lock(frameMutex);
            if(captureEnabled.load() && captureEpoch.load()==generation)
                latestFrame.assign((const char*)jpeg.bytes,jpeg.length);
        }
    } completionHandler:^(NSError* error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            capturePending=false;
            if(captureEpoch.load()!=generation || !captureEnabled.load()){
                if(!error && recorder.isRecording)[recorder stopCaptureWithHandler:nil];
                return;
            }
            if(error){captureEnabled=false;captureStatus=@"Video permission denied or capture failed";}
            else captureStatus=@"Video sharing active";
        });
    }];
}
struct Client {
    int fd; std::string in,out; size_t sent=0;
    Clock::time_point deadline=Clock::now()+std::chrono::seconds(2);
};
std::string wifiIP() {
    ifaddrs* list=nullptr; std::string ip;
    if(getifaddrs(&list)!=0) return ip;
    for(auto p=list;p;p=p->ifa_next) {
        if(!p->ifa_addr || p->ifa_addr->sa_family!=AF_INET || !(p->ifa_flags&IFF_UP) ||
           std::string(p->ifa_name)!="en0") continue;
        char buf[INET_ADDRSTRLEN]{};
        auto* a=reinterpret_cast<sockaddr_in*>(p->ifa_addr);
        if(inet_ntop(AF_INET,&a->sin_addr,buf,sizeof(buf))) ip=buf;
    }
    freeifaddrs(list); return ip;
}
void nonblock(int fd) {
    fcntl(fd,F_SETFL,fcntl(fd,F_GETFL,0)|O_NONBLOCK);
    int yes=1; setsockopt(fd,SOL_SOCKET,SO_NOSIGPIPE,&yes,sizeof(yes));
}
std::string response(int code,const std::string& body,const char* mime="application/json",const std::string& extra="") {
    const char* msg=code==200?"OK":code==400?"Bad Request":code==403?"Forbidden":code==404?"Not Found":code==409?"Conflict":code==429?"Too Many Requests":"Error";
    return "HTTP/1.1 "+std::to_string(code)+" "+msg+"\r\nContent-Type: "+mime+
        "\r\nContent-Length: "+std::to_string(body.size())+
        "\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\n"+extra+"\r\n"+body;
}
std::string json(int code,NSString* message) {
    NSData* data=[NSJSONSerialization dataWithJSONObject:@{@"error":message} options:0 error:nullptr];
    return response(code,std::string((const char*)data.bytes,data.length));
}
std::string ok(NSDictionary* obj) {
    NSData* data=[NSJSONSerialization dataWithJSONObject:obj options:0 error:nullptr];
    return response(200,std::string((const char*)data.bytes,data.length));
}
bool integer(id value,int min,int max,int& out) {
    if(![value isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)value)==CFBooleanGetTypeID()) return false;
    double d=[value doubleValue]; if(!std::isfinite(d)||d<min||d>max||std::floor(d)!=d) return false;
    out=(int)d; return true;
}
std::string route(const std::string& method,const std::string& path,const std::string& body) {
    if(method=="GET"&&path=="/") return response(200,kXXQPadHTML,"text/html; charset=utf-8");
    if(method!="POST") return json(404,@"Not found");
    NSData* data=[NSData dataWithBytes:body.data() length:body.size()];
    id raw=[NSJSONSerialization JSONObjectWithData:data options:0 error:nullptr];
    if(![raw isKindOfClass:NSDictionary.class]) return json(400,@"Invalid JSON");
    NSDictionary* m=raw; int player=0;
    if(!integer(m[@"slot"],1,2,player)) return json(400,@"Invalid player");
    int i=player-1;
    if(path=="/join") {
        static auto window=Clock::now(); static unsigned failures=0;
        auto now=Clock::now(); if(now-window>std::chrono::minutes(1)){window=now;failures=0;}
        if(failures>=12) return json(429,@"Too many attempts; try again later");
        NSString* entered=[m[@"pin"] isKindOfClass:NSString.class]?m[@"pin"]:@"";
        if(pin!=entered.UTF8String){++failures;return json(403,@"Wrong PIN");}
        NSString* token=NSUUID.UUID.UUIDString;
        if(!state.join(i,token.UTF8String)) return json(409,@"Player slot occupied");
        return ok(@{@"token":token,@"slot":@(player)});
    }
    NSString* token=[m[@"token"] isKindOfClass:NSString.class]?m[@"token"]:@"";
    if(token.length!=36) return json(403,@"Join first");
    if(path=="/audio") {
        if(!state.authorized(i,token.UTF8String))return json(403,@"Session expired");
        if(![m[@"cursor"] isKindOfClass:NSNumber.class])return json(400,@"Invalid audio cursor");
        double requested=[m[@"cursor"] doubleValue];
        if(!std::isfinite(requested)||requested<0||requested>9007199254740991.0)return json(400,@"Invalid cursor");
        std::lock_guard<std::mutex> lock(audioMutex);
        if(!captureEnabled.load() || audioSamples.empty())return json(409,@"Waiting for audio");
        uint64_t first=audioCursor-audioSamples.size(),pos=(uint64_t)requested;
        if(pos<first || pos>audioCursor || audioCursor-pos>audioRate/4)
            pos=audioCursor-std::min<uint64_t>(audioSamples.size(),audioRate/10);
        uint64_t end=std::min<uint64_t>(audioCursor,pos+audioRate/5);
        std::string body;body.reserve((end-pos)*2);
        for(auto n=pos;n<end;n++){uint16_t v=(uint16_t)audioSamples[n-first];body.push_back((char)(v&255));body.push_back((char)(v>>8));}
        return response(200,body,"application/octet-stream","X-XXQ-Audio-Cursor: "+std::to_string(end)+"\r\n");
    }
    if(path=="/frame") {
        if(!state.authorized(i,token.UTF8String))return json(403,@"Session expired");
        std::lock_guard<std::mutex> lock(frameMutex);
        if(latestFrame.empty() || !captureEnabled.load())return json(409,@"Waiting for video");
        return response(200,latestFrame,"image/jpeg");
    }
    if(path=="/leave") {state.leave(i,token.UTF8String);return ok(@{@"ok":@YES});}
    if(path!="/input") return json(404,@"Not found");
    int buttons=0;
    NSArray* values=[m[@"axes"] isKindOfClass:NSArray.class]?m[@"axes"]:nil;
    if(!integer(m[@"buttons"],0,65535,buttons)||values.count!=4) return json(400,@"Invalid input");
    std::array<float,4> axes{};
    for(int n=0;n<4;n++){id v=values[n];if(![v isKindOfClass:NSNumber.class]||CFGetTypeID((__bridge CFTypeRef)v)==CFBooleanGetTypeID())return json(400,@"Invalid axis"); double x=[v doubleValue];if(!std::isfinite(x)||x<-1||x>1)return json(400,@"Invalid axis");axes[n]=(float)x;}
    if(!state.update(i,token.UTF8String,(unsigned)buttons,axes))return json(403,@"Session expired; join again");
    return ok(@{@"ok":@YES});
}
void parse(Client& c) {
    const auto end=c.in.find("\r\n\r\n");
    if(end==std::string::npos){if(c.in.size()>4096)c.out=json(400,@"Header too large");return;}
    if(end>4096){c.out=json(400,@"Header too large");return;}
    const auto line=c.in.find("\r\n"), a=c.in.find(' '), b=c.in.find(' ',a+1);
    if(a==std::string::npos||b==std::string::npos||b>=line){c.out=json(400,@"Bad request");return;}
    const auto method=c.in.substr(0,a),path=c.in.substr(a+1,b-a-1);
    size_t length=0;bool hasLength=false,hasType=false;
    for(size_t p=line+2;p<end;) {
        size_t q=c.in.find("\r\n",p);if(q==std::string::npos||q>end)q=end;
        auto h=c.in.substr(p,q-p);auto sep=h.find(':');p=q+2;
        if(sep==std::string::npos){c.out=json(400,@"Bad header");return;}
        auto key=h.substr(0,sep),val=h.substr(sep+1);
        std::transform(key.begin(),key.end(),key.begin(),[](unsigned char x){return (char)std::tolower(x);});
        while(!val.empty()&&(val.front()==' '||val.front()=='\t'))val.erase(0,1);
        if(key=="transfer-encoding"){c.out=json(400,@"Unsupported encoding");return;}
        if(key=="origin"&&val!="http://"+address+":"+std::to_string(port)){c.out=json(403,@"Origin mismatch");return;}
        if(key=="content-type"&&val.rfind("application/json",0)==0)hasType=true;
        if(key=="content-length") {
            if(hasLength||val.empty()||val.size()>4||val.find_first_not_of("0123456789")!=std::string::npos){c.out=json(400,@"Bad length");return;}
            hasLength=true;length=(size_t)std::strtoul(val.c_str(),nullptr,10);
            if(length>1024){c.out=json(400,@"Body too large");return;}
        }
    }
    if(method=="POST"&&(!hasLength||!hasType)){c.out=json(400,@"JSON required");return;}
    if(c.in.size()<end+4+length)return;
    c.out=route(method,path,c.in.substr(end+4,length));
}
void loop() {
    std::vector<Client> clients;
    while(running.load()) {@autoreleasepool {
        std::vector<pollfd> fds{{listenFd,POLLIN,0}};
        for(auto& c:clients) fds.push_back({c.fd,(short)(c.out.empty()?POLLIN:POLLOUT),0});
        int result=poll(fds.data(),(nfds_t)fds.size(),50);
        if(result<0&&errno!=EINTR)break;
        for(int i=(int)clients.size()-1;i>=0;i--) {
            auto& c=clients[i];auto flags=fds[i+1].revents;bool closeNow=Clock::now()>c.deadline||(flags&(POLLERR|POLLNVAL));
            if(!closeNow&&(flags&POLLIN)&&c.out.empty()) {
                char buf[4096];ssize_t n=recv(c.fd,buf,sizeof(buf),0);
                if(n>0){c.in.append(buf,(size_t)n);if(c.in.size()>5200)c.out=json(400,@"Too large");else parse(c);}
                else if(n==0||(errno!=EAGAIN&&errno!=EWOULDBLOCK&&errno!=EINTR))closeNow=true;
            }
            if(!closeNow&&!c.out.empty()&&(flags&POLLOUT)) {
                ssize_t n=send(c.fd,c.out.data()+c.sent,c.out.size()-c.sent,0);
                if(n>0){c.sent+=(size_t)n;if(c.sent==c.out.size())closeNow=true;}
                else if(n<0&&errno!=EAGAIN&&errno!=EWOULDBLOCK&&errno!=EINTR)closeNow=true;
            }
            if((flags&POLLHUP)&&c.out.empty())closeNow=true;
            if(closeNow){close(c.fd);clients.erase(clients.begin()+i);}
        }
        if(fds[0].revents&POLLIN) {
            int fd=accept(listenFd,nullptr,nullptr);
            if(fd>=0){if(clients.size()>=12)close(fd);else{nonblock(fd);clients.push_back({fd});}}
        }
    }}
    for(auto& c:clients)close(c.fd);
    state.reset(); running=false;
}
void stopServer() {
    running=false;
    if(worker.joinable())worker.join();
    if(listenFd>=0){close(listenFd);listenFd=-1;}
    state.reset();
    stopCapture();
}
} // namespace

// The only place that writes remote controller input into the emulator core.
// Called by Host::PumpMessagesOnCPUThread, never by the network thread.
void XXQPadApplyOnCPUThread() {
    const auto inputs=state.snapshot();
    static bool previous[2]={};
    constexpr u32 buttons[]={PadDualshock2::Inputs::PAD_SELECT,PadDualshock2::Inputs::PAD_L3,PadDualshock2::Inputs::PAD_R3,PadDualshock2::Inputs::PAD_START,
        PadDualshock2::Inputs::PAD_L2,PadDualshock2::Inputs::PAD_R2,PadDualshock2::Inputs::PAD_L1,PadDualshock2::Inputs::PAD_R1,
        PadDualshock2::Inputs::PAD_TRIANGLE,PadDualshock2::Inputs::PAD_CIRCLE,PadDualshock2::Inputs::PAD_CROSS,PadDualshock2::Inputs::PAD_SQUARE,
        PadDualshock2::Inputs::PAD_UP,PadDualshock2::Inputs::PAD_RIGHT,PadDualshock2::Inputs::PAD_DOWN,PadDualshock2::Inputs::PAD_LEFT};
    constexpr u32 axes[][2]={{PadDualshock2::Inputs::PAD_L_LEFT,PadDualshock2::Inputs::PAD_L_RIGHT},{PadDualshock2::Inputs::PAD_L_UP,PadDualshock2::Inputs::PAD_L_DOWN},
        {PadDualshock2::Inputs::PAD_R_LEFT,PadDualshock2::Inputs::PAD_R_RIGHT},{PadDualshock2::Inputs::PAD_R_UP,PadDualshock2::Inputs::PAD_R_DOWN}};
    for(int i=0;i<2;i++){
        const auto& in=inputs[i];if(!in.active&&!previous[i])continue;
        auto* pad=Pad::GetPad(static_cast<u8>(i));if(!pad || pad->GetType()!=Pad::ControllerType::DualShock2)continue;
        for(unsigned b=0;b<16;b++)pad->Set(buttons[b],(in.buttons&(1u<<b))?1.f:0.f);
        for(int a=0;a<4;a++){pad->Set(axes[a][0],std::max(0.f,-in.axes[a]));pad->Set(axes[a][1],std::max(0.f,in.axes[a]));}
        previous[i]=in.active;
    }
}

@implementation ARMSX2Bridge (XXQPad)
+ (NSString*)xxqStart {
    if(running.load())return [self xxqStatus];
    stopServer(); address=wifiIP();
    if(address.empty())return @"Connect iPhone to Wi-Fi first.";
    listenFd=socket(AF_INET,SOCK_STREAM,0);
    if(listenFd<0)return @"Unable to create listener.";
    nonblock(listenFd);int yes=1;setsockopt(listenFd,SOL_SOCKET,SO_REUSEADDR,&yes,sizeof(yes));
    sockaddr_in local{};local.sin_len=sizeof(local);local.sin_family=AF_INET;local.sin_port=htons(port);
    if(inet_pton(AF_INET,address.c_str(),&local.sin_addr)!=1||bind(listenFd,(sockaddr*)&local,sizeof(local))!=0||listen(listenFd,12)!=0){stopServer();return @"Cannot bind Wi-Fi listener. Check Local Network permission and port.";}
    Host::RunOnCPUThread([](){
        Host::SetBaseIntSettingValue("ARMSX2iOS/Gamepad","MultitapMode",1);
        Host::SetBaseStringSettingValue("Pad1","Type","DualShock2");
        Host::SetBaseStringSettingValue("Pad2","Type","DualShock2");
        ARMSX2ApplyIOSMultitapConfig("xxQ Remote");
        if(VMManager::HasValidVM()) VMManager::ApplySettings();
    },true);
    pin=std::to_string(100000+arc4random_uniform(900000));running=true;
    static id observer=nil;
    if(!observer)observer=[NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification*){stopServer();}];
    worker=std::thread(loop);
    return [self xxqStatus];
}
+ (void)xxqStop {stopServer();}
+ (void)xxqVideoStart {if(running.load())startCapture();}
+ (void)xxqVideoStop {stopCapture();}
+ (void)xxqVideoQuality:(NSInteger)width {captureWidth=width<=480?480:width<=640?640:960;}
+ (NSString*)xxqVideoStatus {return captureStatus;}
+ (NSString*)xxqStatus {
    if(!running.load())return @"Offline";
    auto s=state.snapshot();
    return [NSString stringWithFormat:@"http://%s:%d\nPIN: %s\nP1: %@  P2: %@",address.c_str(),port,pin.c_str(),s[0].active?@"connected":@"waiting",s[1].active?@"connected":@"waiting"];
}
@end
