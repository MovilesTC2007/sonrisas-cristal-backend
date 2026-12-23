#!/bin/sh
# Trust this container's own network, where both tunnels connect from
ip route | awk '/scope link/ { print "set_real_ip_from " $1 ";" }' > /run/trusted_proxies.conf
