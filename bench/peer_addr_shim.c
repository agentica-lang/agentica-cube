/* Loaded into cserver (LD_PRELOAD) by the benchmark: each accepted IPv4 connection gets its own 127.x.y.z address. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <netinet/in.h>
#include <stdatomic.h>
#include <sys/socket.h>

int accept(int fd, struct sockaddr *addr, socklen_t *len) {
	static int (*real_accept)(int, struct sockaddr *, socklen_t *);
	static atomic_uint next = 1;
	if (!real_accept) real_accept = (int (*)(int, struct sockaddr *, socklen_t *))dlsym(RTLD_NEXT, "accept");

	int client = real_accept(fd, addr, len);
	if (client >= 0 && addr && addr->sa_family == AF_INET) {
		unsigned n = atomic_fetch_add(&next, 1) & 0xffffff;
		((struct sockaddr_in *)addr)->sin_addr.s_addr = htonl(0x7f000000u | n);
	}
	return client;
}
