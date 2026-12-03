@@ 478
int __inet_bind(struct sock *sk, struct sockaddr_unsized *uaddr, int addr_len,
		u32 flags)
@@ 483
	struct net *net = sock_net(sk);
@@ 514
	snum = ntohs(addr->sin_port);
	err = -EACCES;
	if (!(flags & BIND_NO_CAP_NET_BIND_SERVICE) &&
	    snum && inet_port_requires_bind_service(net, snum) &&
	    !ns_capable(net->user_ns, CAP_NET_BIND_SERVICE))
		goto out;
