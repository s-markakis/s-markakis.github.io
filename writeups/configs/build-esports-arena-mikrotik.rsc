# Build: The Esports Arena Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-esports-arena.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== STAGE-SW — C9300-24UX · ports, SVIs, routed uplink =====
# STAGE-SW — CRS317-1G-16S+, Layer 2: players, servers, referee, all on one switch chip
/system identity set name=STAGE-SW
/interface bridge add name=bridge vlan-filtering=yes
/interface bridge port
add bridge=bridge interface=sfp-sfpplus1 pvid=10 comment="TEAM A seats 1-5 (sfp1-5)"
add bridge=bridge interface=sfp-sfpplus6 pvid=10 comment="TEAM B seats 1-5 (sfp6-10)"
add bridge=bridge interface=sfp-sfpplus11 pvid=15 comment="match servers (main, spare)"
add bridge=bridge interface=sfp-sfpplus13 pvid=20 comment="referee + capture-box mgmt"
add bridge=bridge interface=sfp-sfpplus16 frame-types=admit-only-vlan-tagged comment="POD-R1"
/interface bridge vlan
add bridge=bridge vlan-ids=10,15 tagged=sfp-sfpplus16
add bridge=bridge vlan-ids=20 tagged=bridge,sfp-sfpplus16
# the switch's own address, in the ops VLAN
/interface vlan add name=v20-mgmt interface=bridge vlan-id=20
/ip address add address=10.90.20.2/24 interface=v20-mgmt
/ip route add gateway=10.90.20.1
# each player seat: exactly one MAC, pinned (= Cisco sticky port-security max 1)
/interface bridge port set [find interface=sfp-sfpplus1] learn=no
/interface bridge host add bridge=bridge interface=sfp-sfpplus1 \
    mac-address=00:11:22:00:10:01
# … one per seat
# the pod's own router, a CCR2004: trunk from STAGE-SW on sfp-sfpplus1, CORE on sfp-sfpplus2
/system identity set name=POD-R1
/interface vlan
add name=v10-players interface=sfp-sfpplus1 vlan-id=10
add name=v15-servers interface=sfp-sfpplus1 vlan-id=15
add name=v20-ops interface=sfp-sfpplus1 vlan-id=20
/ip address
add address=10.90.10.1/24 interface=v10-players
add address=10.90.15.1/24 interface=v15-servers
add address=10.90.20.1/24 interface=v20-ops
# the pod's only door: a routed /30 (a pure L3 port)
/ip address add address=10.90.255.2/30 interface=sfp-sfpplus2
/ip route add gateway=10.90.255.1
# ===== BOOTCAMP-SW — C9300-48P =====
# BOOTCAMP-SW — CRS354-48G-4S+2Q+: 42 practice PCs + servers on VLAN 11
/system identity set name=BOOTCAMP-SW
/interface bridge add name=bridge vlan-filtering=yes
/interface bridge port
add bridge=bridge interface=sfp-sfpplus1 frame-types=admit-only-vlan-tagged comment="CORE"
add bridge=bridge interface=ether1 pvid=11 comment="bootcamp PCs + practice servers \
    (ether1-42)"
/interface bridge vlan
add bridge=bridge vlan-ids=11 tagged=sfp-sfpplus1
add bridge=bridge vlan-ids=99 tagged=bridge,sfp-sfpplus1
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.90.99.14/24 interface=v99-mgmt
/ip route add gateway=10.90.99.1
# ===== PROD-SW — C9300-24UX · NDI-ready =====
# PROD-SW — CRS326-24S+2Q+: IGMP snooping and a querier on the bridge
# enforcement OFF now, ON at the end (lock-out safety)
/interface bridge add name=bridge vlan-filtering=no igmp-snooping=yes \
    multicast-querier=yes
:for i from=1 to=14 do={ /interface bridge port add bridge=bridge \
    interface=("sfp-sfpplus" . $i) pvid=30 }
/interface bonding add name=bond-core slaves=sfp-sfpplus23,sfp-sfpplus24 mode=802.3ad
/interface bridge port add bridge=bridge interface=bond-core \
    frame-types=admit-only-vlan-tagged
/interface bridge vlan add bridge=bridge vlan-ids=30 tagged=bond-core
/interface bridge vlan add bridge=bridge vlan-ids=99 tagged=bridge,bond-core
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.90.99.12/24 interface=v99-mgmt
/ip route add gateway=10.90.99.1
# now safe to enforce VLANs
/interface bridge set bridge vlan-filtering=yes
# ===== FOH-SW — C9200L-24P =====
# FOH-SW — CRS328-24P-4S+: arena AP trunks + press desks
/system identity set name=FOH-SW
/interface bridge add name=bridge vlan-filtering=yes
/interface bridge port
add bridge=bridge interface=sfp-sfpplus1 frame-types=admit-only-vlan-tagged comment="CORE"
add bridge=bridge interface=ether1 pvid=99 comment="arena AP, local switching (ether1-8)"
add bridge=bridge interface=ether9 pvid=40 comment="press desk (ether9-16)"
/interface bridge vlan
add bridge=bridge vlan-ids=40,50 \
    tagged=sfp-sfpplus1,ether1,ether2,ether3,ether4,ether5,ether6,ether7,ether8
# the APs get 99 untagged, from their port's pvid
add bridge=bridge vlan-ids=99 tagged=bridge,sfp-sfpplus1
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.90.99.13/24 interface=v99-mgmt
/ip route add gateway=10.90.99.1
# ===== CORE — C9300-48T · links, SVIs, routes =====
# CORE — CRS326-24S+2Q+, Layer 2 only: every VLAN goes to EDGE, which routes (see the appendix)
/system identity set name=CORE
/interface bridge add name=bridge vlan-filtering=no
/interface bonding add name=bond-prod slaves=sfp-sfpplus4,sfp-sfpplus5 mode=802.3ad \
    comment="PROD-SW"
/interface bridge port
add bridge=bridge interface=sfp-sfpplus1 frame-types=admit-only-vlan-tagged comment="EDGE"
add bridge=bridge interface=sfp-sfpplus2 pvid=255 comment="POD-R1, the /30"
add bridge=bridge interface=sfp-sfpplus3 frame-types=admit-only-vlan-tagged \
    comment="BOOTCAMP-SW"
add bridge=bridge interface=bond-prod frame-types=admit-only-vlan-tagged
add bridge=bridge interface=sfp-sfpplus6 frame-types=admit-only-vlan-tagged \
    comment="FOH-SW"
/interface bridge vlan
add bridge=bridge vlan-ids=11 tagged=sfp-sfpplus1,sfp-sfpplus3
add bridge=bridge vlan-ids=30 tagged=sfp-sfpplus1,bond-prod
add bridge=bridge vlan-ids=40,50 tagged=sfp-sfpplus1,sfp-sfpplus6
add bridge=bridge vlan-ids=255 tagged=sfp-sfpplus1
add bridge=bridge vlan-ids=99 tagged=bridge,sfp-sfpplus1,sfp-sfpplus3,bond-prod,sfp-sfpplus6
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.90.99.2/24 interface=v99-mgmt
/ip route add gateway=10.90.99.1
/interface bridge set bridge vlan-filtering=yes
# on EDGE (CCR2116), port sfp-sfpplus1: one VLAN interface replaces each Cisco SVI
#   /interface vlan add name=v11-bootcamp interface=sfp-sfpplus1 vlan-id=11
#   /ip address add address=10.90.11.1/24 interface=v11-bootcamp
#   … v30-prod, v40-press and v99-mgmt the same way
# the pod's /30 and the way to its three subnets
#   /interface vlan add name=v255-pod interface=sfp-sfpplus1 vlan-id=255
#   /ip address add address=10.90.255.1/30 interface=v255-pod
#   /ip route add dst-address=10.90.10.0/24 gateway=10.90.255.2
#   /ip route add dst-address=10.90.15.0/24 gateway=10.90.255.2
#   /ip route add dst-address=10.90.20.0/24 gateway=10.90.255.2
# ===== DNS-ALLOW (10.90.20.53) — Unbound: every name is NXDOMAIN unless it's on the list =====
# POD-R1: the CRS317 switches the pod, this small CCR2004 routes it with a
# stateful firewall (software routing, but identical for both teams; measure it)
# input = TO the router; forward = THROUGH it; first match wins; end drop = default-deny
/ip firewall filter
add chain=forward action=accept connection-state=established,related,untracked
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=v10-players out-interface=v15-servers \
    protocol=udp dst-port=27015-27020
add chain=forward action=accept in-interface=v10-players dst-address=10.90.20.53 \
    protocol=udp dst-port=53
add chain=forward action=drop in-interface=v10-players protocol=udp dst-port=53,853 \
    log=yes log-prefix=DNS-BYPASS
add chain=forward action=accept in-interface=v10-players out-interface=sfp-sfpplus2 \
    protocol=tcp dst-port=443
add chain=forward action=accept in-interface=sfp-sfpplus2 src-address=10.90.30.0/24 \
    out-interface=v15-servers \
    protocol=udp dst-port=27020 comment="observers: delayed spectator feed only"
# TCP DNS and the servers' results API, as on the Cisco side
add chain=forward action=accept in-interface=v10-players dst-address=10.90.20.53 \
    protocol=tcp dst-port=53
add chain=forward action=accept in-interface=v15-servers out-interface=sfp-sfpplus2 \
    protocol=tcp dst-port=443
add chain=forward action=accept in-interface=v20-ops
add chain=forward action=drop log=yes log-prefix=POD-DROP
# the router itself: ops only
add chain=input action=accept connection-state=established,related,untracked
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=icmp
add chain=input action=accept in-interface=v20-ops
add chain=input action=drop log=yes log-prefix=IN-DROP
# ===== CORE — what the bootcamp, production and press may reach =====
# EDGE (CCR2116) — it routes every VLAN, so the whole matrix is one stateful chain here
/interface list add name=WAN
/interface list member
add list=WAN interface=ether1
add list=WAN interface=ether2
# input = TO the router; forward = THROUGH it; first match wins; end drop = default-deny
/ip firewall filter
add chain=input action=accept connection-state=established,related,untracked
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=icmp
add chain=input action=accept in-interface=v99-mgmt
add chain=input action=accept in-interface=v255-pod src-address=10.90.20.0/24 comment="ops"
add chain=input action=accept in-interface-list=!WAN protocol=udp dst-port=67 comment="DHCP"
add chain=input action=drop log=yes log-prefix=IN-DROP
add chain=forward action=accept connection-state=established,related,untracked
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=v255-pod src-address=10.90.20.0/24 \
    comment="ops reaches everything"
add chain=forward action=accept in-interface=v255-pod out-interface-list=WAN protocol=tcp \
    dst-port=443 comment="players and servers: POD-R1 has already filtered them"
add chain=forward action=accept in-interface=v30-prod out-interface=v255-pod \
    dst-address=10.90.15.0/24 protocol=udp dst-port=27020 comment="delayed feed"
# the cloud ingest: use your provider's address and port
add chain=forward action=accept in-interface=v30-prod src-address=10.90.30.21-10.90.30.22 \
    dst-address=192.0.2.50 protocol=udp dst-port=9000 comment="encoders, SRT"
add chain=forward action=accept in-interface=v11-bootcamp out-interface-list=WAN
add chain=forward action=accept in-interface=v40-press out-interface-list=WAN
add chain=forward action=drop log=yes log-prefix=FWD-DROP
# ===== STAGE-SW — SPAN all player and server ports to the capture box =====
# CRS3xx port mirroring: seats and servers (sfp1-12) copied to the capture box on sfp15
:for i from=1 to=12 do={
  /interface ethernet switch port set ("sfp-sfpplus" . $i) mirror-ingress=yes mirror-egress=yes
}
/interface ethernet switch set switch1 mirror-target=sfp-sfpplus15
# (smaller switch chips name the source with mirror-source on the switch instead)
# ===== Capture box — 10-minute files, 48 hours kept =====
# EDGE — CCR2116: two ISPs, per-ISP NAT, tracked default. The inside VLANs are already on
# sfp-sfpplus1 (step 5), so there is no transit network; only the public is new
/interface vlan add name=v50-public interface=sfp-sfpplus1 vlan-id=50
/ip address add address=10.90.48.1/21 interface=v50-public
/ip address add address=203.0.113.10/29 interface=ether1 comment="ISP A"
/ip address add address=198.51.100.10/29 interface=ether2 comment="ISP B"
# a probe pinned to each ISP; default via A, B as the backup (check-gateway)
/ip route add dst-address=1.1.1.1/32 gateway=203.0.113.9 scope=10
/ip route add dst-address=9.9.9.9/32 gateway=198.51.100.9 scope=10
/ip route add dst-address=0.0.0.0/0 gateway=1.1.1.1 target-scope=11 check-gateway=ping \
    distance=1 comment="main: ISP A"
/ip route add dst-address=0.0.0.0/0 gateway=9.9.9.9 target-scope=11 check-gateway=ping \
    distance=2 comment="backup: ISP B"
# the public joins step 6's firewall, above its final drop
/ip firewall filter add chain=forward action=accept in-interface=v50-public \
    out-interface-list=WAN place-before=[find log-prefix=FWD-DROP]
# encoder 1's pin to ISP B is a routing rule, in the next block
# per-ISP source NAT
/ip firewall nat
add chain=srcnat out-interface=ether1 action=masquerade
add chain=srcnat out-interface=ether2 action=masquerade
# ===== EDGE — who may use which ISP (zone pairs) =====
# EDGE (CCR2116) — interface lists for zones, routing tables for "which ISP"
/routing table add name=isp-b fib
/routing table add name=isp-a-only fib
/ip route
add dst-address=0.0.0.0/0 gateway=203.0.113.9 distance=1 routing-table=isp-a-only
add dst-address=0.0.0.0/0 gateway=9.9.9.9 target-scope=11 check-gateway=ping distance=1 \
    routing-table=isp-b
/routing rule
add dst-address=10.90.0.0/16 action=lookup-only-in-table table=main
add src-address=10.90.30.21/32 action=lookup table=isp-b comment="encoder 1 on ISP \
    B"
add src-address=10.90.48.0/21 action=lookup-only-in-table table=isp-a-only \
    comment="public: ISP A or nothing"
# ===== EDGE — classify on the way in, queue on the way out =====
# EDGE — on RouterOS the gotcha doesn't exist: mangle in the forward chain
# runs before srcnat, so inside addresses are still visible when marking
/ip firewall address-list
add list=CRIT address=10.90.10.0/24
add list=CRIT address=10.90.15.0/24
add list=CRIT address=10.90.20.0/24
add list=CRIT address=10.90.30.22
/ip firewall mangle
add chain=forward action=mark-packet new-packet-mark=crit out-interface=ether1 \
    src-address-list=CRIT passthrough=no
add chain=forward action=mark-packet new-packet-mark=rest out-interface=ether1 \
    passthrough=no
/queue type add name=fq kind=fq-codel
/queue tree
add name=ISP-A parent=ether1 max-limit=475M
add name=crit parent=ISP-A packet-mark=crit priority=1 limit-at=285M max-limit=475M \
    queue=fq
add name=rest parent=ISP-A packet-mark=rest priority=8 max-limit=475M queue=fq
# ===== All devices — a known-good config, change logging, one-command rollback =====
# every device — baseline the night before, roll back by restoring it
/system backup save name=matchday-baseline dont-encrypt=no password=********
/export file=matchday-baseline
# risky change on match day: do it in Safe Mode (Ctrl+X), which undoes itself if you lose the session
# full rollback: /system backup load name=matchday-baseline.backup (reboots the device)
# ===== All devices — who may log in, and what may leave =====
# every device; STAGE-SW and POD-R1 use v20-mgmt and v20-ops instead of v99-mgmt
:if ([:len [/interface list find name=MGMT]] = 0) do={
  /interface list add name=MGMT
  /interface list member add list=MGMT interface=v99-mgmt
}
# SSH and WinBox only, and only from the management addresses
/ip service disable telnet,ftp,www,api,api-ssl
/ip service set ssh,winbox address=10.90.99.0/24,10.90.20.0/24
/user add name=netadmin group=full password=********
/user disable admin
# RouterOS also answers below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=MGMT
/tool mac-server mac-winbox set allowed-interface-list=MGMT
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=MGMT
# this design has no IPv6, so it is off, not merely unfiltered
/ipv6 settings set disable-ipv6=yes
# EDGE only
# a private address with no route here ends here: it never leaves by a WAN
/ip route
add blackhole dst-address=10.0.0.0/8 distance=250
add blackhole dst-address=172.16.0.0/12 distance=250
add blackhole dst-address=192.168.0.0/16 distance=250
# on BOOTCAMP-SW and FOH-SW: only the uplink may answer DHCP or announce an IPv6 router (7.22+)
/interface bridge set bridge dhcp-snooping=yes ra-guard=yes
/interface bridge port set [find interface=sfp-sfpplus1] trusted=yes trusted-ra=yes
