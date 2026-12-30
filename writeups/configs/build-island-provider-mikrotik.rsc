# Build: The Island Internet Provider — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-island-provider.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== EDGE1 · step 1 · Four Routers, One Network =====
/system identity set name=EDGE1
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/interface vlan add name=mgmt vlan-id=99 interface=core
/ip address
add address=10.255.0.1/24 interface=core
add address=10.255.99.1/24 interface=mgmt
/ipv6 address add address=2001:db8:0:1::1/64 interface=core advertise=no
/system ntp client set enabled=yes
/system ntp client servers add address=10.255.99.20
# ===== EDGE1 · step 2 · Who Serves Which Home =====
/routing bfd configuration add interfaces=core min-rx=300ms min-tx=300ms multiplier=3
/routing bgp instance add name=island as=64500 router-id=10.255.0.1

/routing filter rule
add chain=to-servers rule="if (dst == 0.0.0.0/0 || dst == ::/0) { accept }" \
    comment="the servers need one way out, not the table"
add chain=to-servers rule="reject"
/routing bgp connection
add name=EDGE2-v4 instance=island local.role=ibgp local.address=10.255.0.1 \
    remote.address=10.255.0.2 remote.as=64500 afi=ip use-bfd=yes nexthop-choice=force-self
add name=EDGE2-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::1 \
    remote.address=2001:db8:0:1::2 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self
add name=BNG1-v4 instance=island local.role=ibgp local.address=10.255.0.1 \
    remote.address=10.255.0.11 remote.as=64500 afi=ip use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
add name=BNG1-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::1 \
    remote.address=2001:db8:0:1::11 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
add name=BNG2-v4 instance=island local.role=ibgp local.address=10.255.0.1 \
    remote.address=10.255.0.12 remote.as=64500 afi=ip use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
add name=BNG2-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::1 \
    remote.address=2001:db8:0:1::12 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
# ===== EDGE1 · step 3 · Two Carriers, No Shortcut =====
/ip address add address=100.127.1.2/30 interface=up
/ipv6 address add address=3fff:1::2/64 interface=up advertise=no
/routing bfd configuration add interfaces=up min-rx=300ms min-tx=300ms multiplier=3
/routing rpki add group=roa address=10.255.99.20 port=3323 refresh-interval=300 \
    retry-interval=60 expire-interval=172800
/routing filter rule
add chain=carrier-in rule="if (dst in 203.0.113.0/24 || dst in 2001:db8::/32) { reject }" \
    comment="our own"
add chain=carrier-in rule="if (dst == 0.0.0.0/0 || dst == ::/0) { reject }" \
    comment="no default"
add chain=carrier-in rule="if (dst in 10.0.0.0/8 || dst in 100.64.0.0/10) { reject }"
add chain=carrier-in rule="if (dst in 172.16.0.0/12 || dst in 192.168.0.0/16) { reject }"
add chain=carrier-in rule="if (afi ipv4 && dst-len > 24) { reject }"
add chain=carrier-in rule="if (afi ipv6 && dst-len > 64) { reject }" \
    comment="48 on the real internet"
add chain=carrier-in rule="rpki-verify roa"
add chain=carrier-in rule="if (rpki invalid) { reject }"
add chain=carrier-in rule="set bgp-local-pref 200; accept"
add chain=carrier-out rule="if (dst == 203.0.113.0/24) { accept }"
add chain=carrier-out rule="if (dst == 2001:db8::/32) { accept }"
add chain=carrier-out rule="reject" comment="never a road between two carriers"
/routing bgp connection
add name=carrier-v4 instance=island local.role=ebgp local.address=100.127.1.2 \
    remote.address=100.127.1.1 remote.as=64501 afi=ip use-bfd=yes input.filter=carrier-in \
    output.filter-chain=carrier-out
add name=carrier-v6 instance=island local.role=ebgp local.address=3fff:1::2 \
    remote.address=3fff:1::1 remote.as=64501 afi=ipv6 use-bfd=yes input.filter=carrier-in \
    output.filter-chain=carrier-out
# ===== EDGE1 · step 7 · The Provider's Own Doors =====
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept in-interface=up src-address=100.127.1.1 protocol=tcp \
    dst-port=179 comment="the carrier's BGP"
add chain=input action=accept in-interface=up src-address=100.127.1.1 protocol=udp \
    dst-port=3784,3785 comment="and BFD"
add chain=input action=accept in-interface=up protocol=icmp limit=20,20:packet
add chain=input action=accept in-interface=core src-address=10.255.0.0/24
add chain=input action=accept in-interface=mgmt src-address=10.255.99.0/24
add chain=input action=drop
/ip firewall raw
add chain=prerouting action=drop in-interface=up src-address=203.0.113.0/24 \
    comment="our own address, from outside"
add chain=prerouting action=drop in-interface=up dst-address=!203.0.113.0/24 \
    src-address=!100.127.1.1 comment="not for us"
add chain=prerouting action=drop in-interface=up dst-address=10.0.0.0/8
/ip firewall filter
add chain=forward action=drop out-interface=up src-address=!203.0.113.0/24 \
    comment="only our own addresses leave the island"
add chain=forward action=drop in-interface=up out-interface=up
/ipv6 firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=icmpv6 limit=50,50:packet
add chain=input action=accept in-interface=up src-address=3fff:1::1/128 protocol=tcp \
    dst-port=179
add chain=input action=accept in-interface=up src-address=3fff:1::1/128 protocol=udp \
    dst-port=3784,3785
add chain=input action=accept in-interface=core src-address=2001:db8:0:1::/64
add chain=input action=drop
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop in-interface=up src-address=2001:db8::/32 \
    comment="our own address, from outside"
add chain=forward action=accept in-interface=up dst-address=2001:db8:1000::/36 \
    comment="homes: their own router decides"
add chain=forward action=drop in-interface=up comment="nothing else on the island"
add chain=forward action=accept out-interface=up src-address=2001:db8:0:1::/64 \
    protocol=icmpv6 comment="packet too big, from the servers"
add chain=forward action=drop out-interface=up src-address=!2001:db8:1000::/36
# ===== EDGE2 · step 1 · Four Routers, One Network =====
/system identity set name=EDGE2
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/interface vlan add name=mgmt vlan-id=99 interface=core
/ip address
add address=10.255.0.2/24 interface=core
add address=10.255.99.2/24 interface=mgmt
/ipv6 address add address=2001:db8:0:1::2/64 interface=core advertise=no
/system ntp client set enabled=yes
/system ntp client servers add address=10.255.99.20
# ===== EDGE2 · step 2 · Who Serves Which Home =====
/routing bfd configuration add interfaces=core min-rx=300ms min-tx=300ms multiplier=3
/routing bgp instance add name=island as=64500 router-id=10.255.0.2

/routing filter rule
add chain=to-servers rule="if (dst == 0.0.0.0/0 || dst == ::/0) { accept }" \
    comment="the servers need one way out, not the table"
add chain=to-servers rule="reject"
/routing bgp connection
add name=EDGE1-v4 instance=island local.role=ibgp local.address=10.255.0.2 \
    remote.address=10.255.0.1 remote.as=64500 afi=ip use-bfd=yes nexthop-choice=force-self
add name=EDGE1-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::2 \
    remote.address=2001:db8:0:1::1 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self
add name=BNG1-v4 instance=island local.role=ibgp local.address=10.255.0.2 \
    remote.address=10.255.0.11 remote.as=64500 afi=ip use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
add name=BNG1-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::2 \
    remote.address=2001:db8:0:1::11 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
add name=BNG2-v4 instance=island local.role=ibgp local.address=10.255.0.2 \
    remote.address=10.255.0.12 remote.as=64500 afi=ip use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
add name=BNG2-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::2 \
    remote.address=2001:db8:0:1::12 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.default-originate=always output.filter-chain=to-servers
# ===== EDGE2 · step 3 · Two Carriers, No Shortcut =====
/ip address add address=100.127.2.2/30 interface=up
/ipv6 address add address=3fff:2::2/64 interface=up advertise=no
/routing bfd configuration add interfaces=up min-rx=300ms min-tx=300ms multiplier=3
/routing rpki add group=roa address=10.255.99.20 port=3323 refresh-interval=300 \
    retry-interval=60 expire-interval=172800
/routing filter rule
add chain=carrier-in rule="if (dst in 203.0.113.0/24 || dst in 2001:db8::/32) { reject }" \
    comment="our own"
add chain=carrier-in rule="if (dst == 0.0.0.0/0 || dst == ::/0) { reject }" \
    comment="no default"
add chain=carrier-in rule="if (dst in 10.0.0.0/8 || dst in 100.64.0.0/10) { reject }"
add chain=carrier-in rule="if (dst in 172.16.0.0/12 || dst in 192.168.0.0/16) { reject }"
add chain=carrier-in rule="if (afi ipv4 && dst-len > 24) { reject }"
add chain=carrier-in rule="if (afi ipv6 && dst-len > 64) { reject }" \
    comment="48 on the real internet"
add chain=carrier-in rule="rpki-verify roa"
add chain=carrier-in rule="if (rpki invalid) { reject }"
add chain=carrier-in rule="set bgp-local-pref 100; accept"
add chain=carrier-out rule="if (dst == 203.0.113.0/24) { set bgp-path-prepend 2; accept }"
add chain=carrier-out rule="if (dst == 2001:db8::/32) { set bgp-path-prepend 2; accept }"
add chain=carrier-out rule="reject" comment="never a road between two carriers"
/routing bgp connection
add name=carrier-v4 instance=island local.role=ebgp local.address=100.127.2.2 \
    remote.address=100.127.2.1 remote.as=64502 afi=ip use-bfd=yes input.filter=carrier-in \
    output.filter-chain=carrier-out
add name=carrier-v6 instance=island local.role=ebgp local.address=3fff:2::2 \
    remote.address=3fff:2::1 remote.as=64502 afi=ipv6 use-bfd=yes input.filter=carrier-in \
    output.filter-chain=carrier-out
# ===== EDGE2 · step 7 · The Provider's Own Doors =====
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept in-interface=up src-address=100.127.2.1 protocol=tcp \
    dst-port=179 comment="the carrier's BGP"
add chain=input action=accept in-interface=up src-address=100.127.2.1 protocol=udp \
    dst-port=3784,3785 comment="and BFD"
add chain=input action=accept in-interface=up protocol=icmp limit=20,20:packet
add chain=input action=accept in-interface=core src-address=10.255.0.0/24
add chain=input action=accept in-interface=mgmt src-address=10.255.99.0/24
add chain=input action=drop
/ip firewall raw
add chain=prerouting action=drop in-interface=up src-address=203.0.113.0/24 \
    comment="our own address, from outside"
add chain=prerouting action=drop in-interface=up dst-address=!203.0.113.0/24 \
    src-address=!100.127.2.1 comment="not for us"
add chain=prerouting action=drop in-interface=up dst-address=10.0.0.0/8
/ip firewall filter
add chain=forward action=drop out-interface=up src-address=!203.0.113.0/24 \
    comment="only our own addresses leave the island"
add chain=forward action=drop in-interface=up out-interface=up
/ipv6 firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=icmpv6 limit=50,50:packet
add chain=input action=accept in-interface=up src-address=3fff:2::1/128 protocol=tcp \
    dst-port=179
add chain=input action=accept in-interface=up src-address=3fff:2::1/128 protocol=udp \
    dst-port=3784,3785
add chain=input action=accept in-interface=core src-address=2001:db8:0:1::/64
add chain=input action=drop
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop in-interface=up src-address=2001:db8::/32 \
    comment="our own address, from outside"
add chain=forward action=accept in-interface=up dst-address=2001:db8:1000::/36 \
    comment="homes: their own router decides"
add chain=forward action=drop in-interface=up comment="nothing else on the island"
add chain=forward action=accept out-interface=up src-address=2001:db8:0:1::/64 \
    protocol=icmpv6 comment="packet too big, from the servers"
add chain=forward action=drop out-interface=up src-address=!2001:db8:1000::/36
# ===== BNG1 · step 1 · Four Routers, One Network =====
/system identity set name=BNG1
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/interface vlan add name=mgmt vlan-id=99 interface=core
/ip address
add address=10.255.0.11/24 interface=core
add address=10.255.99.11/24 interface=mgmt
/ipv6 address add address=2001:db8:0:1::11/64 interface=core advertise=no
/system ntp client set enabled=yes
/system ntp client servers add address=10.255.99.20
# ===== BNG1 · step 2 · Who Serves Which Home =====
/routing bfd configuration add interfaces=core min-rx=300ms min-tx=300ms multiplier=3
/routing bgp instance add name=island as=64500 router-id=10.255.0.11

/ip route
add dst-address=203.0.113.0/24 blackhole comment="the island"
add dst-address=203.0.113.0/28 blackhole comment="this server's public addresses"
/ipv6 route add dst-address=2001:db8::/32 blackhole comment="the island"
/ip firewall address-list
add list=announce address=203.0.113.0/24
add list=announce address=203.0.113.0/28
/ipv6 firewall address-list add list=announce address=2001:db8::/32
/routing filter rule
add chain=homes rule="if (dst in 2001:db8:1000::/36 && dst-len == 56) { accept }"
add chain=homes rule="if (dst in 203.0.113.0/24 || dst == 2001:db8::/32) { accept }"
add chain=homes rule="reject"
/routing bgp connection
add name=EDGE1-v4 instance=island local.role=ibgp local.address=10.255.0.11 \
    remote.address=10.255.0.1 remote.as=64500 afi=ip use-bfd=yes nexthop-choice=force-self \
    output.network=announce output.redistribute=dhcp,static output.filter-chain=homes
add name=EDGE1-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::11 \
    remote.address=2001:db8:0:1::1 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.network=announce output.redistribute=dhcp,static \
    output.filter-chain=homes
add name=EDGE2-v4 instance=island local.role=ibgp local.address=10.255.0.11 \
    remote.address=10.255.0.2 remote.as=64500 afi=ip use-bfd=yes nexthop-choice=force-self \
    output.network=announce output.redistribute=dhcp,static output.filter-chain=homes
add name=EDGE2-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::11 \
    remote.address=2001:db8:0:1::2 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.network=announce output.redistribute=dhcp,static \
    output.filter-chain=homes
# ===== BNG1 · step 4 · Four Hundred Front Doors =====
/interface list add name=homes
/ip address add address=100.64.255.1/32 interface=lo \
    comment="the address every home sees as its gateway"
/ppp profile add name=home local-address=100.64.255.1 dns-server=100.64.255.1 \
    change-tcp-mss=yes only-one=yes \
    interface-list=homes use-ipv6=yes
/ppp aaa set use-radius=yes accounting=yes interim-update=5m
/radius add service=ppp address=10.255.99.20 secret="********" timeout=1s
/interface pppoe-server server add service-name=island interface=acc default-profile=home \
    authentication=chap \
    max-mtu=1492 max-mru=1492 keepalive-timeout=10 one-session-per-host=yes disabled=no
/ip dns set servers=9.9.9.9,149.112.112.112 allow-remote-requests=yes
/ipv6 firewall mangle
add chain=forward protocol=tcp tcp-flags=syn in-interface-list=homes tcp-mss=1433-65535 \
    action=change-mss new-mss=1432 comment="change-tcp-mss does this for IPv4 only"
add chain=forward protocol=tcp tcp-flags=syn out-interface-list=homes tcp-mss=1433-65535 \
    action=change-mss new-mss=1432
# ===== BNG1 · step 5 · Fences Between Neighbours =====
/ip settings set rp-filter=strict
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=udp dst-port=53 in-interface-list=homes
add chain=input action=accept protocol=tcp dst-port=53 in-interface-list=homes
add chain=input action=accept protocol=icmp in-interface-list=homes limit=20,20:packet
add chain=input action=drop in-interface-list=homes \
    comment="a home never reaches the router itself"
add chain=input action=accept in-interface=mgmt src-address=10.255.99.0/24 \
    comment="the provider's office"
add chain=input action=accept in-interface=core src-address=10.255.0.0/24
add chain=input action=drop comment="everything else"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=drop in-interface-list=homes out-interface-list=homes \
    comment="no home reaches another"
add chain=forward action=drop in-interface-list=homes dst-address-list=private \
    comment="no home reaches the provider"
add chain=forward action=accept in-interface-list=homes out-interface=core
add chain=forward action=drop comment="everything else"
/ip firewall address-list
add list=private address=10.0.0.0/8
add list=private address=100.64.0.0/10
add list=private address=172.16.0.0/12
add list=private address=192.168.0.0/16
/ipv6 firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop in-interface-list=homes out-interface-list=homes
add chain=forward action=jump jump-target=own in-interface-list=homes \
    comment="step 6: each home, its own prefix"
add chain=forward action=drop in-interface-list=homes dst-address=2001:db8::/36 \
    comment="the provider's own"
# ===== BNG1 · step 6 · One Address for 32 Homes =====
/ip firewall nat
add chain=srcnat out-interface=core src-address=100.64.0.10 protocol=tcp action=src-nat \
    to-addresses=203.0.113.0 to-ports=1024-3023
add chain=srcnat out-interface=core src-address=100.64.0.10 protocol=udp action=src-nat \
    to-addresses=203.0.113.0 to-ports=1024-3023
add chain=srcnat out-interface=core src-address=100.64.0.11 protocol=tcp action=src-nat \
    to-addresses=203.0.113.0 to-ports=3024-5023
add chain=srcnat out-interface=core src-address=100.64.0.11 protocol=udp action=src-nat \
    to-addresses=203.0.113.0 to-ports=3024-5023
add chain=srcnat out-interface=core src-address=100.64.0.12 protocol=tcp action=src-nat \
    to-addresses=203.0.113.0 to-ports=5024-7023
add chain=srcnat out-interface=core src-address=100.64.0.12 protocol=udp action=src-nat \
    to-addresses=203.0.113.0 to-ports=5024-7023
add chain=srcnat out-interface=core src-address=100.64.0.0/10 protocol=icmp action=src-nat \
    to-addresses=203.0.113.0
add chain=srcnat out-interface=core src-address=10.255.0.11 dst-address=!10.0.0.0/8 \
    action=src-nat \
    to-addresses=203.0.113.15 comment="the server itself: names and updates"
/interface pppoe-server
add name=home1 user=home1 service=island
add name=home2 user=home2 service=island
add name=home3 user=home3 service=island
/ipv6 firewall filter
add chain=own action=return in-interface=home1 src-address=2001:db8:1000:100::/56
add chain=own action=return in-interface=home2 src-address=2001:db8:1000:200::/56
add chain=own action=return in-interface=home3 src-address=2001:db8:1000:300::/56
add chain=own action=drop comment="another home's address"
# whoever is online already comes back, under the new name
/ppp active remove [find]
# ===== BNG1 · step 7 · The Provider's Own Doors =====
/ipv6 firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=icmpv6 limit=50,50:packet
add chain=input action=accept in-interface-list=homes protocol=udp dst-port=547 \
    src-address=fe80::/10 comment="homes ask for their prefix"
add chain=input action=accept in-interface=core src-address=2001:db8:0:1::/64
add chain=input action=drop
add chain=forward action=accept in-interface=core out-interface-list=homes \
    comment="the home router decides"
add chain=forward action=accept in-interface-list=homes out-interface=core
add chain=forward action=drop
# ===== BNG2 · step 1 · Four Routers, One Network =====
/system identity set name=BNG2
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/interface vlan add name=mgmt vlan-id=99 interface=core
/ip address
add address=10.255.0.12/24 interface=core
add address=10.255.99.12/24 interface=mgmt
/ipv6 address add address=2001:db8:0:1::12/64 interface=core advertise=no
/system ntp client set enabled=yes
/system ntp client servers add address=10.255.99.20
# ===== BNG2 · step 2 · Who Serves Which Home =====
/routing bfd configuration add interfaces=core min-rx=300ms min-tx=300ms multiplier=3
/routing bgp instance add name=island as=64500 router-id=10.255.0.12

/ip route
add dst-address=203.0.113.0/24 blackhole comment="the island"
add dst-address=203.0.113.16/28 blackhole comment="this server's public addresses"
/ipv6 route add dst-address=2001:db8::/32 blackhole comment="the island"
/ip firewall address-list
add list=announce address=203.0.113.0/24
add list=announce address=203.0.113.16/28
/ipv6 firewall address-list add list=announce address=2001:db8::/32
/routing filter rule
add chain=homes rule="if (dst in 2001:db8:1000::/36 && dst-len == 56) { accept }"
add chain=homes rule="if (dst in 203.0.113.0/24 || dst == 2001:db8::/32) { accept }"
add chain=homes rule="reject"
/routing bgp connection
add name=EDGE1-v4 instance=island local.role=ibgp local.address=10.255.0.12 \
    remote.address=10.255.0.1 remote.as=64500 afi=ip use-bfd=yes nexthop-choice=force-self \
    output.network=announce output.redistribute=dhcp,static output.filter-chain=homes
add name=EDGE1-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::12 \
    remote.address=2001:db8:0:1::1 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.network=announce output.redistribute=dhcp,static \
    output.filter-chain=homes
add name=EDGE2-v4 instance=island local.role=ibgp local.address=10.255.0.12 \
    remote.address=10.255.0.2 remote.as=64500 afi=ip use-bfd=yes nexthop-choice=force-self \
    output.network=announce output.redistribute=dhcp,static output.filter-chain=homes
add name=EDGE2-v6 instance=island local.role=ibgp local.address=2001:db8:0:1::12 \
    remote.address=2001:db8:0:1::2 remote.as=64500 afi=ipv6 use-bfd=yes \
    nexthop-choice=force-self output.network=announce output.redistribute=dhcp,static \
    output.filter-chain=homes
# ===== BNG2 · step 4 · Four Hundred Front Doors =====
/interface list add name=homes
/ip address add address=100.64.255.1/32 interface=lo \
    comment="the address every home sees as its gateway"
/ppp profile add name=home local-address=100.64.255.1 dns-server=100.64.255.1 \
    change-tcp-mss=yes only-one=yes \
    interface-list=homes use-ipv6=yes
/ppp aaa set use-radius=yes accounting=yes interim-update=5m
/radius add service=ppp address=10.255.99.20 secret="********" timeout=1s
/interface pppoe-server server add service-name=island interface=acc default-profile=home \
    authentication=chap \
    max-mtu=1492 max-mru=1492 keepalive-timeout=10 one-session-per-host=yes disabled=no
/ip dns set servers=9.9.9.9,149.112.112.112 allow-remote-requests=yes
/ipv6 firewall mangle
add chain=forward protocol=tcp tcp-flags=syn in-interface-list=homes tcp-mss=1433-65535 \
    action=change-mss new-mss=1432 comment="change-tcp-mss does this for IPv4 only"
add chain=forward protocol=tcp tcp-flags=syn out-interface-list=homes tcp-mss=1433-65535 \
    action=change-mss new-mss=1432
# ===== BNG2 · step 5 · Fences Between Neighbours =====
/ip settings set rp-filter=strict
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=udp dst-port=53 in-interface-list=homes
add chain=input action=accept protocol=tcp dst-port=53 in-interface-list=homes
add chain=input action=accept protocol=icmp in-interface-list=homes limit=20,20:packet
add chain=input action=drop in-interface-list=homes \
    comment="a home never reaches the router itself"
add chain=input action=accept in-interface=mgmt src-address=10.255.99.0/24 \
    comment="the provider's office"
add chain=input action=accept in-interface=core src-address=10.255.0.0/24
add chain=input action=drop comment="everything else"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=drop in-interface-list=homes out-interface-list=homes \
    comment="no home reaches another"
add chain=forward action=drop in-interface-list=homes dst-address-list=private \
    comment="no home reaches the provider"
add chain=forward action=accept in-interface-list=homes out-interface=core
add chain=forward action=drop comment="everything else"
/ip firewall address-list
add list=private address=10.0.0.0/8
add list=private address=100.64.0.0/10
add list=private address=172.16.0.0/12
add list=private address=192.168.0.0/16
/ipv6 firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop in-interface-list=homes out-interface-list=homes
add chain=forward action=jump jump-target=own in-interface-list=homes \
    comment="step 6: each home, its own prefix"
add chain=forward action=drop in-interface-list=homes dst-address=2001:db8::/36 \
    comment="the provider's own"
# ===== BNG2 · step 6 · One Address for 32 Homes =====
/ip firewall nat
add chain=srcnat out-interface=core src-address=100.64.0.10 protocol=tcp action=src-nat \
    to-addresses=203.0.113.16 to-ports=1024-3023
add chain=srcnat out-interface=core src-address=100.64.0.10 protocol=udp action=src-nat \
    to-addresses=203.0.113.16 to-ports=1024-3023
add chain=srcnat out-interface=core src-address=100.64.0.11 protocol=tcp action=src-nat \
    to-addresses=203.0.113.16 to-ports=3024-5023
add chain=srcnat out-interface=core src-address=100.64.0.11 protocol=udp action=src-nat \
    to-addresses=203.0.113.16 to-ports=3024-5023
add chain=srcnat out-interface=core src-address=100.64.0.12 protocol=tcp action=src-nat \
    to-addresses=203.0.113.16 to-ports=5024-7023
add chain=srcnat out-interface=core src-address=100.64.0.12 protocol=udp action=src-nat \
    to-addresses=203.0.113.16 to-ports=5024-7023
add chain=srcnat out-interface=core src-address=100.64.0.0/10 protocol=icmp action=src-nat \
    to-addresses=203.0.113.16
add chain=srcnat out-interface=core src-address=10.255.0.12 dst-address=!10.0.0.0/8 \
    action=src-nat \
    to-addresses=203.0.113.31 comment="the server itself: names and updates"
/interface pppoe-server
add name=home1 user=home1 service=island
add name=home2 user=home2 service=island
add name=home3 user=home3 service=island
/ipv6 firewall filter
add chain=own action=return in-interface=home1 src-address=2001:db8:1000:100::/56
add chain=own action=return in-interface=home2 src-address=2001:db8:1000:200::/56
add chain=own action=return in-interface=home3 src-address=2001:db8:1000:300::/56
add chain=own action=drop comment="another home's address"
# whoever is online already comes back, under the new name
/ppp active remove [find]
# ===== BNG2 · step 7 · The Provider's Own Doors =====
/ipv6 firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=icmpv6 limit=50,50:packet
add chain=input action=accept in-interface-list=homes protocol=udp dst-port=547 \
    src-address=fe80::/10 comment="homes ask for their prefix"
add chain=input action=accept in-interface=core src-address=2001:db8:0:1::/64
add chain=input action=drop
add chain=forward action=accept in-interface=core out-interface-list=homes \
    comment="the home router decides"
add chain=forward action=accept in-interface-list=homes out-interface=core
add chain=forward action=drop
