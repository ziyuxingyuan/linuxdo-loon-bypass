// LinuxDoBypass v2: 只对 LINUX DO 把 Loon 假 IP (198.18.0.0/15) 改写成 doh.pub 真实 IP，绑 en0 直出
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

static int (*orig_connect)(int, const struct sockaddr *, socklen_t);
static char fake_hosts[4][64];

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

static void load_hosts(void) {
    int n = 0;
    FILE *f = fopen("/var/jb/etc/linuxdo_bypass_hosts", "r");
    if (f) {
        char line[128];
        char *lp = line;
        size_t cap = sizeof(line);
        while (n < 4 && getline(&lp, &cap, f) > 0) {
            if (line[0] && line[0] != '#') { snprintf(fake_hosts[n], 64, "%s", line); n++; }
            lp = line; cap = sizeof(line);
        }
        fclose(f);
    }
    if (n == 0) {
        snprintf(fake_hosts[0], 64, "1.12.12.12");
        snprintf(fake_hosts[1], 64, "120.53.53.53");
        n = 2;
    }
    fake_hosts[n][0] = 0;
}

static int physical_if_index(void) {
    int idx = if_nametoindex("en0");
    if (idx == 0) idx = if_nametoindex("en1");
    return idx;
}

static int is_loon_fake_ipv4(const char *ip) {
    return ip[0]=='1' && ip[1]=='9' && ip[2]=='8' && ip[3]=='.' && ip[4]=='1' && ip[5]=='8' && ip[6]=='.';
}

static int linuxdo_connect(int fd, const struct sockaddr *addr, socklen_t len) {
    char ipbuf[128]; ipbuf[0] = 0;
    if (fd >= 0 && addr != NULL && addr->sa_family == AF_INET && len >= sizeof(struct sockaddr_in)) {
        struct sockaddr_in *sin = (struct sockaddr_in *)addr;
        inet_ntop(AF_INET, &sin->sin_addr, ipbuf, sizeof(ipbuf));
        if (is_loon_fake_ipv4(ipbuf)) {
            const char *tgt = fake_hosts[0];
            inet_pton(AF_INET, tgt, (void *)&sin->sin_addr);
            ld_log("rewrited connect fd=%d %s -> %s", fd, ipbuf, tgt);
        }
    }
    int idx = physical_if_index();
    if (fd >= 0) {
        int rc = setsockopt(fd, IPPROTO_IP, IP_BOUND_IF, &idx, sizeof(idx));
        ld_log("connect fd=%d ip=%s if=%d rc=%d", fd, ipbuf, idx, rc);
    }
    return orig_connect(fd, addr, len);
}

__attribute__((constructor)) static void linuxdo_bypass_init(void) {
    load_hosts();
    ld_log("init start pid=%d en0=%d host0=%s host1=%s", getpid(), physical_if_index(), fake_hosts[0], fake_hosts[1]);
    struct rebinding rebindings[] = {
        { "connect", (void *)linuxdo_connect, (void **)&orig_connect }
    };
    int rc = rebind_symbols(rebindings, 1);
    ld_log("init rc=%d orig=%p", rc, (void *)orig_connect);
}
