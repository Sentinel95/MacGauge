#include <unistd.h>
#include "Probe.h"
#include <CoreFoundation/CoreFoundation.h>
#include <mach/mach.h>
#include <dlfcn.h>
#include <math.h>

double cpuLoad(void) {
    static host_cpu_load_info_data_t last;
    static int ready;
    host_cpu_load_info_data_t now;
    mach_msg_type_number_t n=HOST_CPU_LOAD_INFO_COUNT;
    mach_port_t host=mach_host_self();
    int ok=host_statistics(host,HOST_CPU_LOAD_INFO,(host_info_t)&now,&n);
    mach_port_deallocate(mach_task_self(),host);
    if(ok!=KERN_SUCCESS) return -1;
    double total=0,idle=0;
    for(int i=0;i<CPU_STATE_MAX;i++){
        unsigned delta=now.cpu_ticks[i]-last.cpu_ticks[i];
        total+=delta;
        if(i==CPU_STATE_IDLE) idle=delta;
    }
    last=now;
    if(!ready){ready=1;return -1;}
    return total ? 100*(total-idle)/total : -1;
}
void temperatures(Reading callback){
    static void *lib;
    if(!lib) lib=dlopen("/System/Library/Frameworks/IOKit.framework/IOKit",RTLD_LAZY);
    if(!lib)return;
    CFTypeRef (*create)(CFAllocatorRef)=dlsym(lib,"IOHIDEventSystemClientCreate");
    void (*match)(CFTypeRef,CFDictionaryRef)=dlsym(lib,"IOHIDEventSystemClientSetMatching");
    CFArrayRef (*services)(CFTypeRef)=dlsym(lib,"IOHIDEventSystemClientCopyServices");
    CFTypeRef (*property)(CFTypeRef,CFStringRef)=dlsym(lib,"IOHIDServiceClientCopyProperty");
    CFTypeRef (*event)(CFTypeRef,int,int64_t,int)=dlsym(lib,"IOHIDServiceClientCopyEvent");
    double (*value)(CFTypeRef,int)=dlsym(lib,"IOHIDEventGetFloatValue");
    if(!create||!match||!services||!property||!event||!value)return;
    CFTypeRef client=create(NULL);
    if(!client)return;
    int page=0xff00,usage=5;
    const void *keys[]={CFSTR("PrimaryUsagePage"),CFSTR("PrimaryUsage")};
    const void *vals[]={CFNumberCreate(NULL,kCFNumberIntType,&page),CFNumberCreate(NULL,kCFNumberIntType,&usage)};
    CFDictionaryRef filter=CFDictionaryCreate(NULL,keys,vals,2,&kCFTypeDictionaryKeyCallBacks,&kCFTypeDictionaryValueCallBacks);
    match(client,filter);
    CFArrayRef list=services(client);
    if(list){
        for(CFIndex i=0;i<CFArrayGetCount(list);i++){
            CFTypeRef s=CFArrayGetValueAtIndex(list,i), e=event(s,15,0,0);
            if(!e)continue;
            double temp=value(e,15<<16);
            CFTypeRef name=property(s,CFSTR("Product"));
            char label[256];
            if(name && CFGetTypeID(name)==CFStringGetTypeID() && CFStringGetCString(name,label,sizeof label,kCFStringEncodingUTF8) && temp>0 && temp<130) callback(label,temp);
            if(name)CFRelease(name);
            CFRelease(e);
        }
        CFRelease(list);
    }
    CFRelease(filter);CFRelease(vals[0]);CFRelease(vals[1]);CFRelease(client);
}
#include <sys/sysctl.h>
#include <sys/socket.h>
#include <net/if.h>
#include <net/route.h>
#include <stdlib.h>
#include <string.h>
void networkCounters(void (*callback)(const char *,uint64_t,uint64_t)){
    int mib[]={CTL_NET,PF_ROUTE,0,0,NET_RT_IFLIST2,0};
    size_t size=0;
    if(sysctl(mib,6,NULL,&size,NULL,0)||!size)return;
    char *data=malloc(size);
    if(!data)return;
    if(!sysctl(mib,6,data,&size,NULL,0)){
        for(size_t pos=0;pos+4<=size;){
            struct if_msghdr2 h={0};
            memcpy(&h,data+pos,4);
            if(h.ifm_msglen<4||h.ifm_msglen>size-pos)break;
            if(h.ifm_type==RTM_IFINFO2 && h.ifm_msglen>=sizeof h){
                memcpy(&h,data+pos,sizeof h);
                char name[IF_NAMESIZE];
                if((h.ifm_flags&IFF_UP)&&if_indextoname(h.ifm_index,name)&&strncmp(name,"en",2)==0)
                    callback(name,h.ifm_data.ifi_ibytes,h.ifm_data.ifi_obytes);
            }
            pos+=h.ifm_msglen;
        }
    }
    free(data);
}

MGMemory readMemory(void) {
    MGMemory m={0};
    m.swap=-1;
    vm_statistics64_data_t vm={0};
    mach_msg_type_number_t count=HOST_VM_INFO64_COUNT;
    mach_port_t host=mach_host_self();
    if(host_statistics64(host,HOST_VM_INFO64,(host_info64_t)&vm,&count)==KERN_SUCCESS)
        m=calculateMemory(vm.internal_page_count,vm.purgeable_count,vm.external_page_count,
                          vm.wire_count,vm.compressor_page_count,getpagesize());
    mach_port_deallocate(mach_task_self(),host);
    struct xsw_usage swap={0};
    size_t size=sizeof swap;
    if(sysctlbyname("vm.swapusage",&swap,&size,NULL,0)==0)m.swap=swap.xsu_used;
    int level=0;
    size=sizeof level;
    if(sysctlbyname("kern.memorystatus_vm_pressure_level",&level,&size,NULL,0)==0)m.pressure=level;
    return m;
}
