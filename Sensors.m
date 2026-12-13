#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <IOKit/IOKitLib.h>
#import <sys/sysctl.h>
// Read-only key layout from Mole's metrics_power_darwin_arm64.go.
// M4 sensor identifiers cross-checked against Stats (see README).
typedef struct {
    uint32_t key;
    uint8_t reserved[24];
    uint32_t size,type,attrs;
    uint8_t result,status,command,pad;
    uint32_t extra;
    uint8_t bytes[32];
} Parameter;
_Static_assert(sizeof(Parameter)==80,"SMC parameter size");
static double sampleSMC(io_connect_t port,const char *name){
    Parameter q={0},answer={0};
    uint32_t k;
    memcpy(&k,name,4);
    q.key=ntohl(k);
    size_t len=sizeof(answer);
    q.command=9;
    if(IOConnectCallStructMethod(port,2,&q,sizeof(q),&answer,&len)||len!=sizeof(answer)||answer.result||answer.size!=4||answer.type!=0x666c7420)return 0;
    q.size=4;
    q.command=5;
    if(IOConnectCallStructMethod(port,2,&q,sizeof(q),&answer,&len)||len!=sizeof(answer)||answer.result)return 0;
    float t;
    memcpy(&t,answer.bytes,4);
    return t>0 && t<130?t:0;
}
static void m4(double *cpu,double *gpu) {
    char chip[128]={0};
    size_t len=sizeof(chip);
    if(sysctlbyname("machdep.cpu.brand_string",chip,&len,NULL,0)||!strstr(chip,"Apple M4"))return;
    io_service_t s=IOServiceGetMatchingService(kIOMainPortDefault,IOServiceMatching("AppleSMC"));
    if(!s)return;
    io_connect_t port=0;
    kern_return_t result=IOServiceOpen(s,mach_task_self(),0,&port);
    IOObjectRelease(s);
    if(result)return;
    double sumC=0,sumG=0;int nC=0,nG=0;
    for(NSString *key in @[@"Te05",@"Te0S",@"Te09",@"Te0H",@"Tp01",@"Tp05",@"Tp09",@"Tp0D",@"Tp0V",@"Tp0Y",@"Tp0b",@"Tp0e",@"Tg0K",@"Tg0L",@"Tg0d",@"Tg0e",@"Tg0j",@"Tg0k"]){
        double t=sampleSMC(port,key.UTF8String);
        if(t<=0)continue;
        if([key hasPrefix:@"Tg"]){sumG+=t;nG++;}
        else{sumC+=t;nC++;}
    }
    if(nC)*cpu=sumC/nC;
    if(nG)*gpu=sumG/nG;
    IOServiceClose(port);
}

// Only temperature services. All optional symbols are resolved at runtime.
void temperatures(double *cpu,double *gpu,double *pmu) {
    @autoreleasepool {m4(cpu,gpu);}
    if(*cpu && *gpu)return;
    void *lib = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit",RTLD_LAZY);
    if(!lib)return;
    CFTypeRef (*create)(CFAllocatorRef)=dlsym(lib,"IOHIDEventSystemClientCreate");
    void (*match)(CFTypeRef,CFDictionaryRef)=dlsym(lib,"IOHIDEventSystemClientSetMatching");
    CFArrayRef (*services)(CFTypeRef)=dlsym(lib,"IOHIDEventSystemClientCopyServices");
    CFTypeRef (*property)(CFTypeRef,CFStringRef)=dlsym(lib,"IOHIDServiceClientCopyProperty");
    CFTypeRef (*event)(CFTypeRef,int,void*,int)=dlsym(lib,"IOHIDServiceClientCopyEvent");
    double (*reading)(CFTypeRef,int)=dlsym(lib,"IOHIDEventGetFloatValue");
    if(create && match && services && property && event && reading){
        @autoreleasepool {
            CFTypeRef client=create(NULL);
            if(client){
                match(client,(__bridge CFDictionaryRef)@{@"PrimaryUsagePage":@0xff00,@"PrimaryUsage":@5});
                NSArray *sensors=CFBridgingRelease(services(client));
                for(id svc in sensors){
                    NSString *name=CFBridgingRelease(property((__bridge CFTypeRef)svc,CFSTR("Product")));
                    if(![name isKindOfClass:NSString.class])continue;
                    NSString *n=name.lowercaseString;
                    double *peak=([n hasPrefix:@"pacc"]||[n hasPrefix:@"eacc"]||[n containsString:@"cpu"]) ? cpu : [n containsString:@"gpu"] ? gpu : [n hasPrefix:@"pmu tdie"] ? pmu : NULL;
                    if(!peak)continue;
                    CFTypeRef sample=event((__bridge CFTypeRef)svc,15,NULL,0);
                    if(sample){
                        double t=reading(sample,15<<16);
                        if(t>*peak&&t<130)*peak=t;
                        CFRelease(sample);
                    }
                }
                CFRelease(client);
            }
        }
    }
    dlclose(lib);
}
#ifdef TEST
int main(){double c=0,g=0,t=0;temperatures(&c,&g,&t);printf("%.1f %.1f %.1f\n",c,g,t);}
#endif

// Physical pages occupied by apps, kernel and compressed storage.
#import <mach/mach.h>
uint64_t usedPhysicalMemory(void) {
    vm_statistics64_data_t vm={0};
    mach_msg_type_number_t count=HOST_VM_INFO64_COUNT;
    mach_port_t host=mach_host_self();
    kern_return_t rc=host_statistics64(host,HOST_VM_INFO64,(host_info64_t)&vm,&count);
    mach_port_deallocate(mach_task_self(),host);
    if(rc!=KERN_SUCCESS)return 0;
    uint64_t pages=(uint64_t)vm.internal_page_count+vm.wire_count+vm.compressor_page_count;
    return pages>vm.purgeable_count?(pages-vm.purgeable_count)*vm_kernel_page_size:0;
}
