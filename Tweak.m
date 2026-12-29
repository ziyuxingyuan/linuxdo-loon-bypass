// LINUX DO (org.linuxdo.community) 单独绕过 Loon TUN：
// 把该 App 发起的 TCP 连接直接绑定到物理网卡 en0，绕过 utun 虚拟网卡。
#import <Foundation/Foundation.h>
#import <sys/socket.h>
#import <netinet/in.h>
#import <arpa/inet.h>
#import <net/if.h>
#import <errno.h>
#import <string.h>
#import <unistd.h>
#import "fishhook.h"

#ifndef IP_BOUND_IF
#define IP_BOUND_IF 25
#endif
#ifndef IPV6_BOUND_IF
#define IPV6_BOUND_IF 36
#endif

static int (*orig_connect)(int, const struct sockaddr *, socklen_t);

static void ld_log(NSString *msg) {
    static NSFileHandle *fh = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *p = [NSTemporaryDirectory() stringByAppendingPathComponent:@"linuxdo_bypass.log"];
        [[NSFileManager defaultManager] createFileAtPath:p contents:nil attributes:nil];
        fh = [NSFileHandle fileHandleForWritingAtPath:p];
    });
    if (fh) {
        NSString *line = [NSString stringWithFormat:@"%@ %@\n", [NSDate date], msg];
        [fh seekToEndOfFile];
        [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
    }
}

static int physical_if_index(void) {
    static int idx = 0;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        idx = if_nametoindex("en0");
        if (idx == 0) idx = if_nametoindex("en1");
    });
    return idx;
}

static int linuxdo_connect(int fd, const struct sockaddr *addr, socklen_t len) {
    if (fd >= 0 && addr != NULL) {
        int idx = physical_if_index();
        NSString *peer = @"?";
        if (addr->sa_family == AF_INET && len >= sizeof(struct sockaddr_in)) {
            const struct sockaddr_in *sin = (const struct sockaddr_in *)addr;
            char buf[INET_ADDRSTRLEN];
            inet_ntop(AF_INET, &sin->sin_addr, buf, sizeof(buf));
            peer = [NSString stringWithFormat:@"%s:%d", buf, ntohs(sin->sin_port)];
            int rc = setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &idx, sizeof(idx));
            ld_log([NSString stringWithFormat:@"connect fd=%d %@ if=%d rc=%d err=%d", fd, peer, idx, rc, errno]);
        } else if (addr->sa_family == AF_INET6 && len >= sizeof(struct sockaddr_in6)) {
            const struct sockaddr_in6 *sin6 = (const struct sockaddr_in6 *)addr;
            char buf[INET6_ADDRSTRLEN];
            inet_ntop(AF_INET6, &sin6->sin6_addr, buf, sizeof(buf));
            peer = [NSString stringWithFormat:@"[%s]:%d", buf, ntohs(sin6->sin6_port)];
            int rc = setsockopt(fd, IPPROTO_IPV6, IPV6_BOUND_IF, &idx, sizeof(idx));
            ld_log([NSString stringWithFormat:@"connect fd=%d %@ if=%d rc=%d err=%d", fd, peer, idx, rc, errno]);
        }
    }
    return orig_connect(fd, addr, len);
}

__attribute__((constructor)) static void linuxdo_bypass_init(void) {
    struct rebinding rebindings[] = {
        { "connect", (void *)linuxdo_connect, (void **)&orig_connect }
    };
    int rc = rebind_symbols(rebindings, 1);
    ld_log([NSString stringWithFormat:@"init rc=%d orig=%p pid=%d en0=%d", rc, orig_connect, getpid(), physical_if_index()]);
}
