// LINUX DO (org.linuxdo.community) 单独绕过 Loon TUN：
// 把该 App 发起的 TCP 连接直接绑定到物理网卡 en0，绕过 utun 虚拟网卡。
#import <Foundation/Foundation.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <net/if.h>
#import <os/log.h>
#import "fishhook.h"

#ifndef IP_BOUND_IF
#define IP_BOUND_IF 25
#endif
#ifndef IPV6_BOUND_IF
#define IPV6_BOUND_IF 36
#endif

static int (*orig_connect)(int, const struct sockaddr *, socklen_t);

static int physical_if_index(void) {
    static int idx = 0;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        idx = if_nametoindex("en0");
        if (idx == 0) {
            idx = if_nametoindex("en1");
        }
    });
    return idx;
}

static int linuxdo_connect(int fd, const struct sockaddr *addr, socklen_t len) {
    if (fd >= 0 && addr != NULL) {
        int idx = physical_if_index();
        if (idx > 0) {
            int rc = 0;
            if (addr->sa_family == AF_INET && len >= sizeof(struct sockaddr_in)) {
                rc = setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &idx, sizeof(idx));
            } else if (addr->sa_family == AF_INET6 && len >= sizeof(struct sockaddr_in6)) {
                rc = setsockopt(fd, IPPROTO_IPV6, IPV6_BOUND_IF, &idx, sizeof(idx));
            }
            if (rc != 0) {
                os_log_error(OS_LOG_DEFAULT, "LinuxDoBypass: setsockopt IP_BOUND_IF failed: %{public}s", strerror(errno));
            }
        } else {
            os_log_error(OS_LOG_DEFAULT, "LinuxDoBypass: en0/en1 not found");
        }
    }
    return orig_connect(fd, addr, len);
}

__attribute__((constructor)) static void linuxdo_bypass_init(void) {
    struct rebinding rebindings[] = {
        { "connect", (void *)linuxdo_connect, (void **)&orig_connect }
    };
    if (rebind_symbols(rebindings, 1) != 0 || orig_connect == NULL) {
        os_log_error(OS_LOG_DEFAULT, "LinuxDoBypass: rebind connect failed");
    } else {
        os_log(OS_LOG_DEFAULT, "LinuxDoBypass: active, en0 index=%{public}d", physical_if_index());
    }
}
