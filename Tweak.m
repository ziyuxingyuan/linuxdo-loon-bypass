// LINUX DO (org.linuxdo.community) 单独绕过 Loon TUN
#include <stdio.h>
#include <stdlib.h>
#include <stdarg.h>
#include <unistd.h>
#include <errno.h>
#include <string.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <net/if.h>
#include "fishhook.h"

#ifndef IP_BOUND_IF
#define IP_BOUND_IF 25
#endif
#ifndef IPV6_BOUND_IF
#define IPV6_BOUND_IF 36
#endif

static int (*orig_connect)(int, const struct sockaddr *, socklen_t);

static void ld_log(const char *fmt, ...) {
    const char *tmp = getenv("TMPDIR");
    if (!tmp) tmp = "/tmp";
    char path[1024];
    snprintf(path, sizeof(path), "%s/linuxdo_bypass.log", tmp);
    FILE *f = fopen(path, "a");
    if (!f) return;
    va_list ap;
    va_start(ap, fmt);
    vfprintf(f, fmt, ap);
    va_end(ap);
    fputc('\n', f);
    fclose(f);
}

static int physical_if_index(void) {
    int idx = if_nametoindex("en0");
    if (idx == 0) idx = if_nametoindex("en1");
    return idx;
}

static int linuxdo_connect(int fd, const struct sockaddr *addr, socklen_t len) {
    if (fd >= 0 && addr != NULL) {
        int idx = physical_if_index();
        char peer[128] = "?";
        if (addr->sa_family == AF_INET && len >= sizeof(struct sockaddr_in)) {
            const struct sockaddr_in *sin = (const struct sockaddr_in *)addr;
            inet_ntop(AF_INET, &sin->sin_addr, peer, sizeof(peer));
            int rc = setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &idx, sizeof(idx));
            ld_log("connect fd=%d %s:%d if=%d rc=%d err=%d", fd, peer, ntohs(sin->sin_port), idx, rc, errno);
        } else if (addr->sa_family == AF_INET6 && len >= sizeof(struct sockaddr_in6)) {
            const struct sockaddr_in6 *sin6 = (const struct sockaddr_in6 *)addr;
            char buf[INET6_ADDRSTRLEN];
            inet_ntop(AF_INET6, &sin6->sin6_addr, buf, sizeof(buf));
            snprintf(peer, sizeof(peer), "[%s]", buf);
            int rc = setsockopt(fd, IPPROTO_IPV6, IPV6_BOUND_IF, &idx, sizeof(idx));
            ld_log("connect fd=%d %s:%d if=%d rc=%d err=%d", fd, peer, ntohs(sin6->sin6_port), idx, rc, errno);
        }
    }
    return orig_connect(fd, addr, len);
}

__attribute__((constructor)) static void linuxdo_bypass_init(void) {
    ld_log("init start pid=%d en0=%d", getpid(), physical_if_index());
    struct rebinding rebindings[] = {
        { "connect", (void *)linuxdo_connect, (void **)&orig_connect }
    };
    int rc = rebind_symbols(rebindings, 1);
    ld_log("init rc=%d orig=%p", rc, (void *)orig_connect);
}
