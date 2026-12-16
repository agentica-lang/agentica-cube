/* Loaded into cserver (LD_PRELOAD) by the benchmark: each accepted IPv4 connection gets its own 127.x.y.z address. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <netinet/in.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/socket.h>

static int (*real_accept)(int, struct sockaddr *, socklen_t *);
static atomic_uint next = 1;

__attribute__((constructor)) static void find_accept(void) {
	real_accept = (int (*)(int, struct sockaddr *, socklen_t *))dlsym(RTLD_NEXT, "accept");
	if (!real_accept) {
		fprintf(stderr, "peer_addr_shim: accept not found: %s\n", dlerror());
		abort();
	}
}

/* glibc declares the address as __SOCKADDR_ARG, a transparent union whose ABI is this plain pointer. */
int accept(int fd, struct sockaddr *addr, socklen_t *len) {
	int client = real_accept(fd, addr, len);
	if (client >= 0 && addr && addr->sa_family == AF_INET) {
		unsigned n = atomic_fetch_add(&next, 1) & 0xffffff;
		((struct sockaddr_in *)addr)->sin_addr.s_addr = htonl(0x7f000000u | n);
	}
	return client;
}
