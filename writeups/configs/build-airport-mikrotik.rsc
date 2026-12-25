# Build: The Airport Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-airport.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== CORE1 · step 1 · One Underlay, Nothing Else =====
/system identity set name=CORE1
/interface ethernet
set sfp28-1 mtu=9198 l2mtu=9216 comment="CORE2"
set sfp28-3 mtu=9198 l2mtu=9216 comment="PE-CHECKIN"
set sfp28-4 mtu=9198 l2mtu=9216 comment="PE-GATES"
set sfp28-5 mtu=9198 l2mtu=9216 comment="PE-BAGS"
set sfp28-6 mtu=9198 l2mtu=9216 comment="PE-DC"
/ip address
add address=10.255.0.1/32 interface=lo
add address=10.255.1.0/31 interface=sfp28-1
add address=10.255.1.2/31 interface=sfp28-3
add address=10.255.1.6/31 interface=sfp28-4
add address=10.255.1.10/31 interface=sfp28-5
add address=10.255.1.14/31 interface=sfp28-6
/routing ospf instance add name=underlay version=2 router-id=10.255.0.1
/routing ospf area add name=backbone area-id=0.0.0.0 instance=underlay
/routing ospf interface-template
add area=backbone interfaces=lo passive
add area=backbone interfaces=sfp28-1 type=ptp cost=4 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-3 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-4 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-5 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-6 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
/routing bfd configuration add interfaces=sfp28-1,sfp28-3,sfp28-4,sfp28-5,sfp28-6 \
    min-rx=100ms min-tx=100ms multiplier=3
# ===== CORE1 · step 2 · Labels: LDP on the Underlay =====
# from RouterOS 7.26 add tcp-md5-key= here to authenticate the LDP sessions
/mpls ldp add afi=ip lsr-id=10.255.0.1 transport-addresses=10.255.0.1
/mpls ldp interface
add interface=sfp28-1
add interface=sfp28-3
add interface=sfp28-4
add interface=sfp28-5
add interface=sfp28-6
# 9198 bytes of IP plus two labels
/mpls interface
add interface=sfp28-1 mpls-mtu=9206
add interface=sfp28-3 mpls-mtu=9206
add interface=sfp28-4 mpls-mtu=9206
add interface=sfp28-5 mpls-mtu=9206
add interface=sfp28-6 mpls-mtu=9206
# a tenant that runs traceroute sees its own gateways, not our fabric
/mpls settings set propagate-ttl=no
# ===== CORE1 · step 3 · The Tenant Control Plane =====
/routing bgp instance add name=fabric as=65010 router-id=10.255.0.1
/routing bgp connection
add name=core2 instance=fabric remote.address=10.255.0.2 \
    local.address=10.255.0.1 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
add name=pe-checkin instance=fabric remote.address=10.255.0.11 \
    local.address=10.255.0.1 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
add name=pe-gates instance=fabric remote.address=10.255.0.12 \
    local.address=10.255.0.1 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
add name=pe-bags instance=fabric remote.address=10.255.0.13 \
    local.address=10.255.0.1 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
add name=pe-dc instance=fabric remote.address=10.255.0.14 \
    local.address=10.255.0.1 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
# ===== CORE1 · step 7 · Two Exits, One per Kind of Traffic =====
/routing filter rule
# an edge may send a default and nothing else
add chain=exit-primary rule="if (dst==0.0.0.0/0) { set bgp-local-pref 200; accept }"
add chain=exit-primary rule="reject"
add chain=exit-backup rule="if (dst==0.0.0.0/0) { set bgp-local-pref 100; accept }"
add chain=exit-backup rule="reject"
/interface vlan
add name=edge-ops interface=sfp28-12 vlan-id=301
add name=edge-cupps interface=sfp28-12 vlan-id=302
add name=edge-retail interface=sfp28-12 vlan-id=305
add name=edge-services interface=sfp28-12 vlan-id=390
/ip vrf
add name=OPS interfaces=edge-ops
add name=CUPPS interfaces=edge-cupps
add name=RETAIL interfaces=edge-retail
add name=SERVICES interfaces=edge-services
/ip address
add address=10.255.2.0/31 interface=edge-ops
add address=10.255.2.2/31 interface=edge-cupps
add address=10.255.2.4/31 interface=edge-retail
add address=10.255.2.8/31 interface=edge-services
# one BGP instance per VRF speaks to the edge
/routing bgp instance
add name=OPS as=65010 router-id=10.255.0.1 vrf=OPS
add name=CUPPS as=65010 router-id=10.255.0.1 vrf=CUPPS
add name=RETAIL as=65010 router-id=10.255.0.1 vrf=RETAIL
add name=SERVICES as=65010 router-id=10.255.0.1 vrf=SERVICES
/routing bgp connection
add name=edge-ops instance=OPS remote.address=10.255.2.1 .as=65020 \
    local.role=ebgp input.filter=exit-primary \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
add name=edge-cupps instance=CUPPS remote.address=10.255.2.3 .as=65020 \
    local.role=ebgp input.filter=exit-primary \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
add name=edge-retail instance=RETAIL remote.address=10.255.2.5 .as=65020 \
    local.role=ebgp input.filter=exit-primary \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
add name=edge-services instance=SERVICES remote.address=10.255.2.9 .as=65020 \
    local.role=ebgp input.filter=exit-primary \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
/routing bgp vpn
add name=OPS instance=fabric vrf=OPS route-distinguisher=10.255.0.1:101 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:101 import.route-targets=65010:101
add name=CUPPS instance=fabric vrf=CUPPS route-distinguisher=10.255.0.1:102 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:102 import.route-targets=65010:102
add name=RETAIL instance=fabric vrf=RETAIL route-distinguisher=10.255.0.1:105 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:105 import.route-targets=65010:105
add name=SERVICES instance=fabric vrf=SERVICES route-distinguisher=10.255.0.1:190 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:190 import.route-targets=65010:190
# ===== CORE1 · step 9 · Passengers: Adding a Whole Tenant =====
/interface vlan
add name=edge-pax interface=sfp28-12 vlan-id=307
/ip vrf
add name=PAX interfaces=edge-pax
/ip address
add address=10.255.2.6/31 interface=edge-pax
# one BGP instance per VRF speaks to the edge
/routing bgp instance
add name=PAX as=65010 router-id=10.255.0.1 vrf=PAX
/routing bgp connection
add name=edge-pax instance=PAX remote.address=10.255.2.7 .as=65020 \
    local.role=ebgp input.filter=exit-backup \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
/routing bgp vpn
add name=PAX instance=fabric vrf=PAX route-distinguisher=10.255.0.1:107 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:107 import.route-targets=65010:107
# ===== CORE1 · step 11 · Protecting the Infrastructure =====
/interface list add name=FABRIC
/interface list member
add list=FABRIC interface=sfp28-1
add list=FABRIC interface=sfp28-3
add list=FABRIC interface=sfp28-4
add list=FABRIC interface=sfp28-5
add list=FABRIC interface=sfp28-6
/interface vlan add name=edge-mgmt interface=sfp28-12 vlan-id=399
/ip address add address=10.255.2.30/31 interface=edge-mgmt
/routing ospf interface-template add area=backbone interfaces=edge-mgmt passive
# the only login prompt is SSH in the main table, which no tenant can reach
/ip service set ssh address=10.255.99.0/24
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20 secret="********"
/user aaa set use-radius=yes
/ip firewall filter
# to the router itself: the fabric and the NOC. A tenant gets DHCP and a ping, nothing else
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=lo action=accept
add chain=input in-interface-list=FABRIC src-address=10.255.0.0/16 action=accept
add chain=input src-address=10.255.2.0/27 protocol=tcp dst-port=179 action=accept
add chain=input protocol=udp dst-port=67 action=accept
add chain=input protocol=icmp limit=50,100:packet action=accept
add chain=input action=drop
# an edge owes us one route; ten is already a fault
/routing bgp connection set [find name~"^edge-"] input.limit-process-routes-ipv4=10
# ===== CORE1 · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
# ===== CORE2 · step 1 · One Underlay, Nothing Else =====
/system identity set name=CORE2
/interface ethernet
set sfp28-1 mtu=9198 l2mtu=9216 comment="CORE1"
set sfp28-3 mtu=9198 l2mtu=9216 comment="PE-CHECKIN"
set sfp28-4 mtu=9198 l2mtu=9216 comment="PE-GATES"
set sfp28-5 mtu=9198 l2mtu=9216 comment="PE-BAGS"
set sfp28-6 mtu=9198 l2mtu=9216 comment="PE-DC"
/ip address
add address=10.255.0.2/32 interface=lo
add address=10.255.1.1/31 interface=sfp28-1
add address=10.255.1.4/31 interface=sfp28-3
add address=10.255.1.8/31 interface=sfp28-4
add address=10.255.1.12/31 interface=sfp28-5
add address=10.255.1.16/31 interface=sfp28-6
/routing ospf instance add name=underlay version=2 router-id=10.255.0.2
/routing ospf area add name=backbone area-id=0.0.0.0 instance=underlay
/routing ospf interface-template
add area=backbone interfaces=lo passive
add area=backbone interfaces=sfp28-1 type=ptp cost=4 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-3 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-4 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-5 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp28-6 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
/routing bfd configuration add interfaces=sfp28-1,sfp28-3,sfp28-4,sfp28-5,sfp28-6 \
    min-rx=100ms min-tx=100ms multiplier=3
# ===== CORE2 · step 2 · Labels: LDP on the Underlay =====
# from RouterOS 7.26 add tcp-md5-key= here to authenticate the LDP sessions
/mpls ldp add afi=ip lsr-id=10.255.0.2 transport-addresses=10.255.0.2
/mpls ldp interface
add interface=sfp28-1
add interface=sfp28-3
add interface=sfp28-4
add interface=sfp28-5
add interface=sfp28-6
# 9198 bytes of IP plus two labels
/mpls interface
add interface=sfp28-1 mpls-mtu=9206
add interface=sfp28-3 mpls-mtu=9206
add interface=sfp28-4 mpls-mtu=9206
add interface=sfp28-5 mpls-mtu=9206
add interface=sfp28-6 mpls-mtu=9206
# a tenant that runs traceroute sees its own gateways, not our fabric
/mpls settings set propagate-ttl=no
# ===== CORE2 · step 3 · The Tenant Control Plane =====
/routing bgp instance add name=fabric as=65010 router-id=10.255.0.2
/routing bgp connection
add name=core1 instance=fabric remote.address=10.255.0.1 \
    local.address=10.255.0.2 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
add name=pe-checkin instance=fabric remote.address=10.255.0.11 \
    local.address=10.255.0.2 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
add name=pe-gates instance=fabric remote.address=10.255.0.12 \
    local.address=10.255.0.2 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
add name=pe-bags instance=fabric remote.address=10.255.0.13 \
    local.address=10.255.0.2 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
add name=pe-dc instance=fabric remote.address=10.255.0.14 \
    local.address=10.255.0.2 local.role=ibgp-rr afi=vpnv4 tcp-md5-key="********"
# ===== CORE2 · step 7 · Two Exits, One per Kind of Traffic =====
/routing filter rule
# an edge may send a default and nothing else
add chain=exit-primary rule="if (dst==0.0.0.0/0) { set bgp-local-pref 200; accept }"
add chain=exit-primary rule="reject"
add chain=exit-backup rule="if (dst==0.0.0.0/0) { set bgp-local-pref 100; accept }"
add chain=exit-backup rule="reject"
/interface vlan
add name=edge-ops interface=sfp28-12 vlan-id=301
add name=edge-cupps interface=sfp28-12 vlan-id=302
add name=edge-retail interface=sfp28-12 vlan-id=305
add name=edge-services interface=sfp28-12 vlan-id=390
/ip vrf
add name=OPS interfaces=edge-ops
add name=CUPPS interfaces=edge-cupps
add name=RETAIL interfaces=edge-retail
add name=SERVICES interfaces=edge-services
/ip address
add address=10.255.3.0/31 interface=edge-ops
add address=10.255.3.2/31 interface=edge-cupps
add address=10.255.3.4/31 interface=edge-retail
add address=10.255.3.8/31 interface=edge-services
# one BGP instance per VRF speaks to the edge
/routing bgp instance
add name=OPS as=65010 router-id=10.255.0.2 vrf=OPS
add name=CUPPS as=65010 router-id=10.255.0.2 vrf=CUPPS
add name=RETAIL as=65010 router-id=10.255.0.2 vrf=RETAIL
add name=SERVICES as=65010 router-id=10.255.0.2 vrf=SERVICES
/routing bgp connection
add name=edge-ops instance=OPS remote.address=10.255.3.1 .as=65020 \
    local.role=ebgp input.filter=exit-backup \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
add name=edge-cupps instance=CUPPS remote.address=10.255.3.3 .as=65020 \
    local.role=ebgp input.filter=exit-backup \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
add name=edge-retail instance=RETAIL remote.address=10.255.3.5 .as=65020 \
    local.role=ebgp input.filter=exit-backup \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
add name=edge-services instance=SERVICES remote.address=10.255.3.9 .as=65020 \
    local.role=ebgp input.filter=exit-backup \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
/routing bgp vpn
add name=OPS instance=fabric vrf=OPS route-distinguisher=10.255.0.2:101 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:101 import.route-targets=65010:101
add name=CUPPS instance=fabric vrf=CUPPS route-distinguisher=10.255.0.2:102 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:102 import.route-targets=65010:102
add name=RETAIL instance=fabric vrf=RETAIL route-distinguisher=10.255.0.2:105 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:105 import.route-targets=65010:105
add name=SERVICES instance=fabric vrf=SERVICES route-distinguisher=10.255.0.2:190 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:190 import.route-targets=65010:190
# ===== CORE2 · step 9 · Passengers: Adding a Whole Tenant =====
/interface vlan
add name=edge-pax interface=sfp28-12 vlan-id=307
/ip vrf
add name=PAX interfaces=edge-pax
/ip address
add address=10.255.3.6/31 interface=edge-pax
# one BGP instance per VRF speaks to the edge
/routing bgp instance
add name=PAX as=65010 router-id=10.255.0.2 vrf=PAX
/routing bgp connection
add name=edge-pax instance=PAX remote.address=10.255.3.7 .as=65020 \
    local.role=ebgp input.filter=exit-primary \
    output.redistribute=bgp-mpls-vpn tcp-md5-key="********"
/routing bgp vpn
add name=PAX instance=fabric vrf=PAX route-distinguisher=10.255.0.2:107 \
    label-allocation-policy=per-vrf export.redistribute=bgp \
    export.route-targets=65010:107 import.route-targets=65010:107
# ===== CORE2 · step 11 · Protecting the Infrastructure =====
/interface list add name=FABRIC
/interface list member
add list=FABRIC interface=sfp28-1
add list=FABRIC interface=sfp28-3
add list=FABRIC interface=sfp28-4
add list=FABRIC interface=sfp28-5
add list=FABRIC interface=sfp28-6
/interface vlan add name=edge-mgmt interface=sfp28-12 vlan-id=399
/ip address add address=10.255.3.30/31 interface=edge-mgmt
/routing ospf interface-template add area=backbone interfaces=edge-mgmt passive
# the only login prompt is SSH in the main table, which no tenant can reach
/ip service set ssh address=10.255.99.0/24
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20 secret="********"
/user aaa set use-radius=yes
/ip firewall filter
# to the router itself: the fabric and the NOC. A tenant gets DHCP and a ping, nothing else
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=lo action=accept
add chain=input in-interface-list=FABRIC src-address=10.255.0.0/16 action=accept
add chain=input src-address=10.255.3.0/27 protocol=tcp dst-port=179 action=accept
add chain=input protocol=udp dst-port=67 action=accept
add chain=input protocol=icmp limit=50,100:packet action=accept
add chain=input action=drop
# an edge owes us one route; ten is already a fault
/routing bgp connection set [find name~"^edge-"] input.limit-process-routes-ipv4=10
# ===== CORE2 · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
# ===== PE-CHECKIN · step 1 · One Underlay, Nothing Else =====
/system identity set name=PE-CHECKIN
/interface ethernet
set sfp-sfpplus1 mtu=9198 l2mtu=9216 comment="CORE1"
set sfp-sfpplus2 mtu=9198 l2mtu=9216 comment="CORE2"
/ip address
add address=10.255.0.11/32 interface=lo
add address=10.255.1.3/31 interface=sfp-sfpplus1
add address=10.255.1.5/31 interface=sfp-sfpplus2
/routing ospf instance add name=underlay version=2 router-id=10.255.0.11
/routing ospf area add name=backbone area-id=0.0.0.0 instance=underlay
/routing ospf interface-template
add area=backbone interfaces=lo passive
add area=backbone interfaces=sfp-sfpplus1 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp-sfpplus2 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
/routing bfd configuration add interfaces=sfp-sfpplus1,sfp-sfpplus2 \
    min-rx=100ms min-tx=100ms multiplier=3
# ===== PE-CHECKIN · step 2 · Labels: LDP on the Underlay =====
# from RouterOS 7.26 add tcp-md5-key= here to authenticate the LDP sessions
/mpls ldp add afi=ip lsr-id=10.255.0.11 transport-addresses=10.255.0.11
/mpls ldp interface
add interface=sfp-sfpplus1
add interface=sfp-sfpplus2
# 9198 bytes of IP plus two labels
/mpls interface
add interface=sfp-sfpplus1 mpls-mtu=9206
add interface=sfp-sfpplus2 mpls-mtu=9206
# a tenant that runs traceroute sees its own gateways, not our fabric
/mpls settings set propagate-ttl=no
# ===== PE-CHECKIN · step 3 · The Tenant Control Plane =====
/routing bgp instance add name=fabric as=65010 router-id=10.255.0.11
/routing bgp connection
add name=core1 instance=fabric remote.address=10.255.0.1 \
    local.address=10.255.0.11 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
add name=core2 instance=fabric remote.address=10.255.0.2 \
    local.address=10.255.0.11 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
# ===== PE-CHECKIN · step 4 · Tenants =====
/interface bridge add name=br-access vlan-filtering=yes
/interface bridge port add bridge=br-access interface=sfp-sfpplus3 \
    comment="trunk to the access switch"
/interface bridge vlan add bridge=br-access vlan-ids=101,111,102,104,114,105,106 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl101 interface=br-access vlan-id=101 comment=STAFF
add name=vl111 interface=br-access vlan-id=111 comment=FIDS
add name=vl102 interface=br-access vlan-id=102 comment=CUPPS
add name=vl104 interface=br-access vlan-id=104 comment=CCTV
add name=vl114 interface=br-access vlan-id=114 comment=ACCESS-CTRL
add name=vl105 interface=br-access vlan-id=105 comment=RETAIL
add name=vl106 interface=br-access vlan-id=106 comment=STATE
/ip vrf
add name=OPS interfaces=vl101,vl111
add name=CUPPS interfaces=vl102
add name=SEC interfaces=vl104,vl114
add name=RETAIL interfaces=vl105
add name=STATE interfaces=vl106
/ip address
add address=10.101.11.1/24 interface=vl101
add address=10.101.111.1/24 interface=vl111
add address=10.102.11.1/24 interface=vl102
add address=10.104.11.1/24 interface=vl104
add address=10.104.111.1/24 interface=vl114
add address=10.105.11.1/24 interface=vl105
add address=10.106.11.1/24 interface=vl106
/routing bgp vpn
add name=OPS instance=fabric vrf=OPS route-distinguisher=10.255.0.11:101 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:101 import.route-targets=65010:101
add name=CUPPS instance=fabric vrf=CUPPS route-distinguisher=10.255.0.11:102 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:102 import.route-targets=65010:102
add name=SEC instance=fabric vrf=SEC route-distinguisher=10.255.0.11:104 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:104 import.route-targets=65010:104
add name=RETAIL instance=fabric vrf=RETAIL route-distinguisher=10.255.0.11:105 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:105 import.route-targets=65010:105
add name=STATE instance=fabric vrf=STATE route-distinguisher=10.255.0.11:106 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:106 import.route-targets=65010:106
# ===== PE-CHECKIN · step 5 · Shared Services Without a Shared Network =====
/interface bridge vlan add bridge=br-access vlan-ids=190 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl190 interface=br-access vlan-id=190 comment=SERVICES
/ip vrf
add name=SERVICES interfaces=vl190
/ip address
add address=10.190.11.1/24 interface=vl190
/routing bgp vpn
add name=SERVICES instance=fabric vrf=SERVICES route-distinguisher=10.255.0.11:190 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:190,65010:9000 \
    import.route-targets=65010:190,65010:9001
/routing bgp vpn
set [find name=OPS] export.route-targets=65010:101,65010:9001 \
    import.route-targets=65010:101,65010:9000
set [find name=CUPPS] export.route-targets=65010:102,65010:9001 \
    import.route-targets=65010:102,65010:9000
set [find name=SEC] export.route-targets=65010:104,65010:9001 \
    import.route-targets=65010:104,65010:9000
set [find name=RETAIL] export.route-targets=65010:105,65010:9001 \
    import.route-targets=65010:105,65010:9000
/ip dhcp-relay
add name=relay101 interface=vl101 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=OPS local-address=10.101.11.1 disabled=no
add name=relay111 interface=vl111 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=OPS local-address=10.101.111.1 disabled=no
add name=relay102 interface=vl102 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=CUPPS local-address=10.102.11.1 disabled=no
add name=relay104 interface=vl104 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.11.1 disabled=no
add name=relay114 interface=vl114 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.111.1 disabled=no
add name=relay105 interface=vl105 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=RETAIL local-address=10.105.11.1 disabled=no
/ip firewall address-list
add list=dns address=10.190.14.10
add list=dns address=10.190.11.10
# stateful: only who may START a session towards or from the servers
/ip firewall filter
add chain=forward connection-state=established,related action=accept
add chain=forward connection-state=invalid action=drop
add chain=forward src-address=10.190.11.10 dst-address=10.190.14.10 action=accept \
    comment="the twin server in the other room"
add chain=forward src-address=10.190.11.0/24 dst-address=10.0.0.0/8 action=drop \
    comment="a server never starts a session to a tenant"
add chain=forward dst-address=10.190.11.0/24 action=jump jump-target=to-servers
# traffic from other closets arrives labelled and leaves the VRF through OUTPUT, not forward
add chain=output dst-address=10.190.11.0/24 action=jump jump-target=to-servers
add chain=to-servers connection-state=established,related action=accept
add chain=to-servers dst-address=10.190.11.10 protocol=udp dst-port=53,67,123 action=accept
add chain=to-servers dst-address=10.190.11.10 protocol=tcp dst-port=53 action=accept
add chain=to-servers src-address=10.190.14.10 dst-address=10.190.11.10 action=accept
add chain=to-servers action=drop comment="nothing else in"
# ===== PE-CHECKIN · step 6 · Ports: One Role Each =====
/system identity set name=ACC-CHECKIN
# only the uplink may answer DHCP or announce an IPv6 router
/interface bridge add name=br vlan-filtering=yes dhcp-snooping=yes ra-guard=yes
/interface bridge port add bridge=br interface=sfp-sfpplus1 comment="PE-CHECKIN" \
    frame-types=admit-only-vlan-tagged trusted=yes
# desks and kiosks: one tenant, isolated from each other by the shared horizon
:for i from=1 to=24 do={
  /interface bridge port add bridge=br interface=("ether" . $i) pvid=102 horizon=2 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
}
:for i from=25 to=32 do={
  /interface bridge port add bridge=br interface=("ether" . $i) pvid=111 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
}
# ...and the same for shops (105), police (106), cameras (104), doors (114), staff (101)
/interface bridge vlan
add bridge=br tagged=sfp-sfpplus1 vlan-ids=101,102,104,105,106,111,114
# everything without a role stays off
:for i from=41 to=48 do={ /interface ethernet disable ("ether" . $i) }
# ===== PE-CHECKIN · step 9 · Passengers: Adding a Whole Tenant =====
/interface bridge vlan add bridge=br-access vlan-ids=117 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl117 interface=br-access vlan-id=117 comment=AP-MGMT
/ip vrf
add name=PAX interfaces=vl117
/ip address
add address=10.107.111.1/24 interface=vl117
/routing bgp vpn
add name=PAX instance=fabric vrf=PAX route-distinguisher=10.255.0.11:107 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:107 import.route-targets=65010:107
/ip dhcp-relay
add name=relay117 interface=vl117 dhcp-server=10.107.114.10 dhcp-server-vrf=PAX \
    local-address=10.107.111.1 disabled=no
/ip firewall filter
add chain=forward src-address=10.107.111.0/24 dst-address=10.107.114.5 \
    protocol=udp dst-port=5246,5247 action=accept
add chain=forward src-address=10.107.111.0/24 action=drop comment="AP ports: CAPWAP only"
# ===== PE-CHECKIN · step 10 · Fences Inside a Tenant =====
/ip firewall filter
# a display hangs in a public hall: it reads the AODB and nothing else
add chain=forward src-address=10.101.111.0/24 dst-address=10.190.14.20 protocol=tcp \
    dst-port=443 action=accept
add chain=forward src-address=10.101.111.0/24 dst-address-list=dns protocol=udp \
    dst-port=53,123 action=accept
add chain=forward src-address=10.101.111.0/24 action=drop
add chain=forward src-address=10.102.11.0/24 dst-address=10.102.0.0/16 action=drop \
    comment="a desk never sees a desk in another building"
add chain=forward src-address=10.104.11.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.11.0/24 action=drop comment="cameras only answer"
add chain=forward src-address=10.104.111.0/24 dst-address=10.104.114.40 protocol=tcp \
    dst-port=443 action=accept
add chain=forward src-address=10.104.111.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.111.0/24 action=drop \
    comment="doors: their server and the clock"
add chain=forward src-address=10.105.11.0/24 dst-address-list=dns protocol=udp \
    dst-port=53,123 action=accept
add chain=forward src-address=10.105.11.0/24 dst-address=10.0.0.0/8 action=drop \
    comment="a shop never sees another shop"
# ===== PE-CHECKIN · step 11 · Protecting the Infrastructure =====
/interface list add name=FABRIC
/interface list member
add list=FABRIC interface=sfp-sfpplus1
add list=FABRIC interface=sfp-sfpplus2
/interface bridge vlan add bridge=br-access vlan-ids=98 tagged=br-access,sfp-sfpplus3
/interface vlan add name=vl98 interface=br-access vlan-id=98 comment="access switch mgmt"
/ip address add address=10.255.111.1/28 interface=vl98
/routing ospf interface-template add area=backbone interfaces=vl98 passive
# the only login prompt is SSH in the main table, which no tenant can reach
/ip service set ssh address=10.255.99.0/24
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20 secret="********"
/user aaa set use-radius=yes
/ip firewall filter
# to the router itself: the fabric and the NOC. A tenant gets DHCP and a ping, nothing else
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=lo action=accept
add chain=input in-interface-list=FABRIC src-address=10.255.0.0/16 action=accept
add chain=input protocol=udp dst-port=67 action=accept
add chain=input protocol=icmp limit=50,100:packet action=accept
add chain=input action=drop
# --- on ACC-CHECKIN
/interface vlan add name=mgmt98 interface=br vlan-id=98
/interface bridge vlan add bridge=br tagged=br,sfp-sfpplus1 vlan-ids=98
/ip address add address=10.255.111.2/28 interface=mgmt98
/ip route add dst-address=10.255.0.0/16 gateway=10.255.111.1
# the only login prompt is SSH in the main table, which no tenant can reach
/ip service set ssh address=10.255.99.0/24
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/ip firewall filter
add chain=input connection-state=established,related action=accept
add chain=input in-interface=mgmt98 src-address=10.255.0.0/16 action=accept
add chain=input action=drop
# ===== PE-CHECKIN · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
# one probe per tenant: a VRF can be broken while the fabric is healthy
/tool netwatch
add name=probe-OPS host=10.101.14.1@OPS type=icmp interval=30s
add name=probe-CUPPS host=10.102.14.1@CUPPS type=icmp interval=30s
add name=probe-SEC host=10.104.14.1@SEC type=icmp interval=30s
# ===== PE-GATES · step 1 · One Underlay, Nothing Else =====
/system identity set name=PE-GATES
/interface ethernet
set sfp-sfpplus1 mtu=9198 l2mtu=9216 comment="CORE1"
set sfp-sfpplus2 mtu=9198 l2mtu=9216 comment="CORE2"
/ip address
add address=10.255.0.12/32 interface=lo
add address=10.255.1.7/31 interface=sfp-sfpplus1
add address=10.255.1.9/31 interface=sfp-sfpplus2
/routing ospf instance add name=underlay version=2 router-id=10.255.0.12
/routing ospf area add name=backbone area-id=0.0.0.0 instance=underlay
/routing ospf interface-template
add area=backbone interfaces=lo passive
add area=backbone interfaces=sfp-sfpplus1 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp-sfpplus2 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
/routing bfd configuration add interfaces=sfp-sfpplus1,sfp-sfpplus2 \
    min-rx=100ms min-tx=100ms multiplier=3
# ===== PE-GATES · step 2 · Labels: LDP on the Underlay =====
# from RouterOS 7.26 add tcp-md5-key= here to authenticate the LDP sessions
/mpls ldp add afi=ip lsr-id=10.255.0.12 transport-addresses=10.255.0.12
/mpls ldp interface
add interface=sfp-sfpplus1
add interface=sfp-sfpplus2
# 9198 bytes of IP plus two labels
/mpls interface
add interface=sfp-sfpplus1 mpls-mtu=9206
add interface=sfp-sfpplus2 mpls-mtu=9206
# a tenant that runs traceroute sees its own gateways, not our fabric
/mpls settings set propagate-ttl=no
# ===== PE-GATES · step 3 · The Tenant Control Plane =====
/routing bgp instance add name=fabric as=65010 router-id=10.255.0.12
/routing bgp connection
add name=core1 instance=fabric remote.address=10.255.0.1 \
    local.address=10.255.0.12 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
add name=core2 instance=fabric remote.address=10.255.0.2 \
    local.address=10.255.0.12 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
# ===== PE-GATES · step 4 · Tenants =====
/interface bridge add name=br-access vlan-filtering=yes
/interface bridge port add bridge=br-access interface=sfp-sfpplus3 \
    comment="trunk to the access switch"
/interface bridge vlan add bridge=br-access vlan-ids=101,111,102,104,114,105,106 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl101 interface=br-access vlan-id=101 comment=STAFF
add name=vl111 interface=br-access vlan-id=111 comment=FIDS
add name=vl102 interface=br-access vlan-id=102 comment=CUPPS
add name=vl104 interface=br-access vlan-id=104 comment=CCTV
add name=vl114 interface=br-access vlan-id=114 comment=ACCESS-CTRL
add name=vl105 interface=br-access vlan-id=105 comment=RETAIL
add name=vl106 interface=br-access vlan-id=106 comment=STATE
/ip vrf
add name=OPS interfaces=vl101,vl111
add name=CUPPS interfaces=vl102
add name=SEC interfaces=vl104,vl114
add name=RETAIL interfaces=vl105
add name=STATE interfaces=vl106
/ip address
add address=10.101.12.1/24 interface=vl101
add address=10.101.112.1/24 interface=vl111
add address=10.102.12.1/24 interface=vl102
add address=10.104.12.1/24 interface=vl104
add address=10.104.112.1/24 interface=vl114
add address=10.105.12.1/24 interface=vl105
add address=10.106.12.1/24 interface=vl106
/routing bgp vpn
add name=OPS instance=fabric vrf=OPS route-distinguisher=10.255.0.12:101 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:101 import.route-targets=65010:101
add name=CUPPS instance=fabric vrf=CUPPS route-distinguisher=10.255.0.12:102 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:102 import.route-targets=65010:102
add name=SEC instance=fabric vrf=SEC route-distinguisher=10.255.0.12:104 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:104 import.route-targets=65010:104
add name=RETAIL instance=fabric vrf=RETAIL route-distinguisher=10.255.0.12:105 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:105 import.route-targets=65010:105
add name=STATE instance=fabric vrf=STATE route-distinguisher=10.255.0.12:106 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:106 import.route-targets=65010:106
# ===== PE-GATES · step 5 · Shared Services Without a Shared Network =====
/routing bgp vpn
set [find name=OPS] export.route-targets=65010:101,65010:9001 \
    import.route-targets=65010:101,65010:9000
set [find name=CUPPS] export.route-targets=65010:102,65010:9001 \
    import.route-targets=65010:102,65010:9000
set [find name=SEC] export.route-targets=65010:104,65010:9001 \
    import.route-targets=65010:104,65010:9000
set [find name=RETAIL] export.route-targets=65010:105,65010:9001 \
    import.route-targets=65010:105,65010:9000
/ip dhcp-relay
add name=relay101 interface=vl101 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=OPS local-address=10.101.12.1 disabled=no
add name=relay111 interface=vl111 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=OPS local-address=10.101.112.1 disabled=no
add name=relay102 interface=vl102 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=CUPPS local-address=10.102.12.1 disabled=no
add name=relay104 interface=vl104 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.12.1 disabled=no
add name=relay114 interface=vl114 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.112.1 disabled=no
add name=relay105 interface=vl105 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=RETAIL local-address=10.105.12.1 disabled=no
/ip firewall address-list
add list=dns address=10.190.14.10
add list=dns address=10.190.11.10
# ===== PE-GATES · step 6 · Ports: One Role Each =====
# ports live on the access switches behind this router:
# same template as ACC-CHECKIN, with the VLANs of this building
# ===== PE-GATES · step 9 · Passengers: Adding a Whole Tenant =====
/interface bridge vlan add bridge=br-access vlan-ids=117 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl117 interface=br-access vlan-id=117 comment=AP-MGMT
/ip vrf
add name=PAX interfaces=vl117
/ip address
add address=10.107.112.1/24 interface=vl117
/routing bgp vpn
add name=PAX instance=fabric vrf=PAX route-distinguisher=10.255.0.12:107 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:107 import.route-targets=65010:107
/ip dhcp-relay
add name=relay117 interface=vl117 dhcp-server=10.107.114.10 dhcp-server-vrf=PAX \
    local-address=10.107.112.1 disabled=no
/ip firewall filter
add chain=forward connection-state=established,related action=accept
add chain=forward src-address=10.107.112.0/24 dst-address=10.107.114.5 \
    protocol=udp dst-port=5246,5247 action=accept
add chain=forward src-address=10.107.112.0/24 action=drop comment="AP ports: CAPWAP only"
# ===== PE-GATES · step 10 · Fences Inside a Tenant =====
/ip firewall filter
# a display hangs in a public hall: it reads the AODB and nothing else
add chain=forward src-address=10.101.112.0/24 dst-address=10.190.14.20 protocol=tcp \
    dst-port=443 action=accept
add chain=forward src-address=10.101.112.0/24 dst-address-list=dns protocol=udp \
    dst-port=53,123 action=accept
add chain=forward src-address=10.101.112.0/24 action=drop
add chain=forward src-address=10.102.12.0/24 dst-address=10.102.0.0/16 action=drop \
    comment="a desk never sees a desk in another building"
add chain=forward src-address=10.104.12.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.12.0/24 action=drop comment="cameras only answer"
add chain=forward src-address=10.104.112.0/24 dst-address=10.104.114.40 protocol=tcp \
    dst-port=443 action=accept
add chain=forward src-address=10.104.112.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.112.0/24 action=drop \
    comment="doors: their server and the clock"
add chain=forward src-address=10.105.12.0/24 dst-address-list=dns protocol=udp \
    dst-port=53,123 action=accept
add chain=forward src-address=10.105.12.0/24 dst-address=10.0.0.0/8 action=drop \
    comment="a shop never sees another shop"
# ===== PE-GATES · step 11 · Protecting the Infrastructure =====
/interface list add name=FABRIC
/interface list member
add list=FABRIC interface=sfp-sfpplus1
add list=FABRIC interface=sfp-sfpplus2
/interface bridge vlan add bridge=br-access vlan-ids=98 tagged=br-access,sfp-sfpplus3
/interface vlan add name=vl98 interface=br-access vlan-id=98 comment="access switch mgmt"
/ip address add address=10.255.112.1/28 interface=vl98
/routing ospf interface-template add area=backbone interfaces=vl98 passive
# the only login prompt is SSH in the main table, which no tenant can reach
/ip service set ssh address=10.255.99.0/24
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20 secret="********"
/user aaa set use-radius=yes
/ip firewall filter
# to the router itself: the fabric and the NOC. A tenant gets DHCP and a ping, nothing else
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=lo action=accept
add chain=input in-interface-list=FABRIC src-address=10.255.0.0/16 action=accept
add chain=input protocol=udp dst-port=67 action=accept
add chain=input protocol=icmp limit=50,100:packet action=accept
add chain=input action=drop
# ===== PE-GATES · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
# one probe per tenant: a VRF can be broken while the fabric is healthy
/tool netwatch
add name=probe-OPS host=10.101.14.1@OPS type=icmp interval=30s
add name=probe-CUPPS host=10.102.14.1@CUPPS type=icmp interval=30s
add name=probe-SEC host=10.104.14.1@SEC type=icmp interval=30s
# ===== PE-BAGS · step 1 · One Underlay, Nothing Else =====
/system identity set name=PE-BAGS
/interface ethernet
set sfp-sfpplus1 mtu=9198 l2mtu=9216 comment="CORE1"
set sfp-sfpplus2 mtu=9198 l2mtu=9216 comment="CORE2"
/ip address
add address=10.255.0.13/32 interface=lo
add address=10.255.1.11/31 interface=sfp-sfpplus1
add address=10.255.1.13/31 interface=sfp-sfpplus2
/routing ospf instance add name=underlay version=2 router-id=10.255.0.13
/routing ospf area add name=backbone area-id=0.0.0.0 instance=underlay
/routing ospf interface-template
add area=backbone interfaces=lo passive
add area=backbone interfaces=sfp-sfpplus1 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp-sfpplus2 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
/routing bfd configuration add interfaces=sfp-sfpplus1,sfp-sfpplus2 \
    min-rx=100ms min-tx=100ms multiplier=3
# ===== PE-BAGS · step 2 · Labels: LDP on the Underlay =====
# from RouterOS 7.26 add tcp-md5-key= here to authenticate the LDP sessions
/mpls ldp add afi=ip lsr-id=10.255.0.13 transport-addresses=10.255.0.13
/mpls ldp interface
add interface=sfp-sfpplus1
add interface=sfp-sfpplus2
# 9198 bytes of IP plus two labels
/mpls interface
add interface=sfp-sfpplus1 mpls-mtu=9206
add interface=sfp-sfpplus2 mpls-mtu=9206
# a tenant that runs traceroute sees its own gateways, not our fabric
/mpls settings set propagate-ttl=no
# ===== PE-BAGS · step 3 · The Tenant Control Plane =====
/routing bgp instance add name=fabric as=65010 router-id=10.255.0.13
/routing bgp connection
add name=core1 instance=fabric remote.address=10.255.0.1 \
    local.address=10.255.0.13 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
add name=core2 instance=fabric remote.address=10.255.0.2 \
    local.address=10.255.0.13 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
# ===== PE-BAGS · step 4 · Tenants =====
/interface bridge add name=br-access vlan-filtering=yes
/interface bridge port add bridge=br-access interface=sfp-sfpplus3 \
    comment="trunk to the access switch"
/interface bridge vlan add bridge=br-access vlan-ids=101,102,103,104,114 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl101 interface=br-access vlan-id=101 comment=STAFF
add name=vl102 interface=br-access vlan-id=102 comment=CUPPS
add name=vl103 interface=br-access vlan-id=103 comment=BAGGAGE
add name=vl104 interface=br-access vlan-id=104 comment=CCTV
add name=vl114 interface=br-access vlan-id=114 comment=ACCESS-CTRL
/ip vrf
add name=OPS interfaces=vl101
add name=CUPPS interfaces=vl102
add name=OT interfaces=vl103
add name=SEC interfaces=vl104,vl114
/ip address
add address=10.101.13.1/24 interface=vl101
add address=10.102.13.1/24 interface=vl102
add address=10.103.13.1/24 interface=vl103
add address=10.104.13.1/24 interface=vl104
add address=10.104.113.1/24 interface=vl114
/routing bgp vpn
add name=OPS instance=fabric vrf=OPS route-distinguisher=10.255.0.13:101 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:101 import.route-targets=65010:101
add name=CUPPS instance=fabric vrf=CUPPS route-distinguisher=10.255.0.13:102 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:102 import.route-targets=65010:102
add name=OT instance=fabric vrf=OT route-distinguisher=10.255.0.13:103 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:103 import.route-targets=65010:103
add name=SEC instance=fabric vrf=SEC route-distinguisher=10.255.0.13:104 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:104 import.route-targets=65010:104
# ===== PE-BAGS · step 5 · Shared Services Without a Shared Network =====
/routing bgp vpn
set [find name=OPS] export.route-targets=65010:101,65010:9001 \
    import.route-targets=65010:101,65010:9000
set [find name=CUPPS] export.route-targets=65010:102,65010:9001 \
    import.route-targets=65010:102,65010:9000
set [find name=OT] export.route-targets=65010:103,65010:9001 \
    import.route-targets=65010:103,65010:9000
set [find name=SEC] export.route-targets=65010:104,65010:9001 \
    import.route-targets=65010:104,65010:9000
/ip dhcp-relay
add name=relay101 interface=vl101 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=OPS local-address=10.101.13.1 disabled=no
add name=relay102 interface=vl102 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=CUPPS local-address=10.102.13.1 disabled=no
add name=relay104 interface=vl104 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.13.1 disabled=no
add name=relay114 interface=vl114 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.113.1 disabled=no
/ip firewall address-list
add list=dns address=10.190.14.10
add list=dns address=10.190.11.10
# ===== PE-BAGS · step 6 · Ports: One Role Each =====
# ports live on the access switches behind this router:
# same template as ACC-CHECKIN, with the VLANs of this building
# ===== PE-BAGS · step 9 · Passengers: Adding a Whole Tenant =====
/interface bridge vlan add bridge=br-access vlan-ids=117 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl117 interface=br-access vlan-id=117 comment=AP-MGMT
/ip vrf
add name=PAX interfaces=vl117
/ip address
add address=10.107.113.1/24 interface=vl117
/routing bgp vpn
add name=PAX instance=fabric vrf=PAX route-distinguisher=10.255.0.13:107 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:107 import.route-targets=65010:107
/ip dhcp-relay
add name=relay117 interface=vl117 dhcp-server=10.107.114.10 dhcp-server-vrf=PAX \
    local-address=10.107.113.1 disabled=no
/ip firewall filter
add chain=forward connection-state=established,related action=accept
add chain=forward src-address=10.107.113.0/24 dst-address=10.107.114.5 \
    protocol=udp dst-port=5246,5247 action=accept
add chain=forward src-address=10.107.113.0/24 action=drop comment="AP ports: CAPWAP only"
# ===== PE-BAGS · step 10 · Fences Inside a Tenant =====
/ip firewall filter
add chain=forward src-address=10.102.13.0/24 dst-address=10.102.0.0/16 action=drop \
    comment="a desk never sees a desk in another building"
add chain=forward src-address=10.104.13.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.13.0/24 action=drop comment="cameras only answer"
add chain=forward src-address=10.104.113.0/24 dst-address=10.104.114.40 protocol=tcp \
    dst-port=443 action=accept
add chain=forward src-address=10.104.113.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.113.0/24 action=drop \
    comment="doors: their server and the clock"
add chain=forward src-address=10.103.13.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.103.13.0/24 action=drop comment="PLCs only answer"
# ===== PE-BAGS · step 11 · Protecting the Infrastructure =====
/interface list add name=FABRIC
/interface list member
add list=FABRIC interface=sfp-sfpplus1
add list=FABRIC interface=sfp-sfpplus2
/interface bridge vlan add bridge=br-access vlan-ids=98 tagged=br-access,sfp-sfpplus3
/interface vlan add name=vl98 interface=br-access vlan-id=98 comment="access switch mgmt"
/ip address add address=10.255.113.1/28 interface=vl98
/routing ospf interface-template add area=backbone interfaces=vl98 passive
# the only login prompt is SSH in the main table, which no tenant can reach
/ip service set ssh address=10.255.99.0/24
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20 secret="********"
/user aaa set use-radius=yes
/ip firewall filter
# to the router itself: the fabric and the NOC. A tenant gets DHCP and a ping, nothing else
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=lo action=accept
add chain=input in-interface-list=FABRIC src-address=10.255.0.0/16 action=accept
add chain=input protocol=udp dst-port=67 action=accept
add chain=input protocol=icmp limit=50,100:packet action=accept
add chain=input action=drop
# ===== PE-BAGS · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
# one probe per tenant: a VRF can be broken while the fabric is healthy
/tool netwatch
add name=probe-OPS host=10.101.14.1@OPS type=icmp interval=30s
add name=probe-CUPPS host=10.102.14.1@CUPPS type=icmp interval=30s
add name=probe-SEC host=10.104.14.1@SEC type=icmp interval=30s
# ===== PE-DC · step 1 · One Underlay, Nothing Else =====
/system identity set name=PE-DC
/interface ethernet
set sfp-sfpplus1 mtu=9198 l2mtu=9216 comment="CORE1"
set sfp-sfpplus2 mtu=9198 l2mtu=9216 comment="CORE2"
/ip address
add address=10.255.0.14/32 interface=lo
add address=10.255.1.15/31 interface=sfp-sfpplus1
add address=10.255.1.17/31 interface=sfp-sfpplus2
/routing ospf instance add name=underlay version=2 router-id=10.255.0.14
/routing ospf area add name=backbone area-id=0.0.0.0 instance=underlay
/routing ospf interface-template
add area=backbone interfaces=lo passive
add area=backbone interfaces=sfp-sfpplus1 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
add area=backbone interfaces=sfp-sfpplus2 type=ptp cost=10 use-bfd=yes \
    auth=sha256 auth-id=1 auth-key="********"
/routing bfd configuration add interfaces=sfp-sfpplus1,sfp-sfpplus2 \
    min-rx=100ms min-tx=100ms multiplier=3
# ===== PE-DC · step 2 · Labels: LDP on the Underlay =====
# from RouterOS 7.26 add tcp-md5-key= here to authenticate the LDP sessions
/mpls ldp add afi=ip lsr-id=10.255.0.14 transport-addresses=10.255.0.14
/mpls ldp interface
add interface=sfp-sfpplus1
add interface=sfp-sfpplus2
# 9198 bytes of IP plus two labels
/mpls interface
add interface=sfp-sfpplus1 mpls-mtu=9206
add interface=sfp-sfpplus2 mpls-mtu=9206
# a tenant that runs traceroute sees its own gateways, not our fabric
/mpls settings set propagate-ttl=no
# ===== PE-DC · step 3 · The Tenant Control Plane =====
/routing bgp instance add name=fabric as=65010 router-id=10.255.0.14
/routing bgp connection
add name=core1 instance=fabric remote.address=10.255.0.1 \
    local.address=10.255.0.14 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
add name=core2 instance=fabric remote.address=10.255.0.2 \
    local.address=10.255.0.14 local.role=ibgp afi=vpnv4 tcp-md5-key="********"
# ===== PE-DC · step 4 · Tenants =====
/interface bridge add name=br-access vlan-filtering=yes
/interface bridge port add bridge=br-access interface=sfp-sfpplus3 \
    comment="trunk to the access switch"
/interface bridge vlan add bridge=br-access vlan-ids=101,102,103,113,104,114,106 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl101 interface=br-access vlan-id=101 comment=STAFF
add name=vl102 interface=br-access vlan-id=102 comment=CUPPS
add name=vl103 interface=br-access vlan-id=103 comment=BAGGAGE
add name=vl113 interface=br-access vlan-id=113 comment=AIRFIELD-LIGHT
add name=vl104 interface=br-access vlan-id=104 comment=CCTV
add name=vl114 interface=br-access vlan-id=114 comment=ACCESS-CTRL
add name=vl106 interface=br-access vlan-id=106 comment=STATE
/ip vrf
add name=OPS interfaces=vl101
add name=CUPPS interfaces=vl102
add name=OT interfaces=vl103,vl113
add name=SEC interfaces=vl104,vl114
add name=STATE interfaces=vl106
/ip address
add address=10.101.14.1/24 interface=vl101
add address=10.102.14.1/24 interface=vl102
add address=10.103.14.1/24 interface=vl103
add address=10.103.114.1/24 interface=vl113
add address=10.104.14.1/24 interface=vl104
add address=10.104.114.1/24 interface=vl114
add address=10.106.14.1/24 interface=vl106
/routing bgp vpn
add name=OPS instance=fabric vrf=OPS route-distinguisher=10.255.0.14:101 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:101 import.route-targets=65010:101
add name=CUPPS instance=fabric vrf=CUPPS route-distinguisher=10.255.0.14:102 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:102 import.route-targets=65010:102
add name=OT instance=fabric vrf=OT route-distinguisher=10.255.0.14:103 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:103 import.route-targets=65010:103
add name=SEC instance=fabric vrf=SEC route-distinguisher=10.255.0.14:104 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:104 import.route-targets=65010:104
add name=STATE instance=fabric vrf=STATE route-distinguisher=10.255.0.14:106 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:106 import.route-targets=65010:106
# ===== PE-DC · step 5 · Shared Services Without a Shared Network =====
/interface bridge vlan add bridge=br-access vlan-ids=190 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl190 interface=br-access vlan-id=190 comment=SERVICES
/ip vrf
add name=SERVICES interfaces=vl190
/ip address
add address=10.190.14.1/24 interface=vl190
/routing bgp vpn
add name=SERVICES instance=fabric vrf=SERVICES route-distinguisher=10.255.0.14:190 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:190,65010:9000 \
    import.route-targets=65010:190,65010:9001
/routing bgp vpn
set [find name=OPS] export.route-targets=65010:101,65010:9001 \
    import.route-targets=65010:101,65010:9000
set [find name=CUPPS] export.route-targets=65010:102,65010:9001 \
    import.route-targets=65010:102,65010:9000
set [find name=OT] export.route-targets=65010:103,65010:9001 \
    import.route-targets=65010:103,65010:9000
set [find name=SEC] export.route-targets=65010:104,65010:9001 \
    import.route-targets=65010:104,65010:9000
/ip dhcp-relay
add name=relay101 interface=vl101 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=OPS local-address=10.101.14.1 disabled=no
add name=relay102 interface=vl102 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=CUPPS local-address=10.102.14.1 disabled=no
add name=relay104 interface=vl104 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.14.1 disabled=no
add name=relay114 interface=vl114 dhcp-server=10.190.14.10,10.190.11.10 \
    dhcp-server-vrf=SEC local-address=10.104.114.1 disabled=no
/ip firewall address-list
add list=dns address=10.190.14.10
add list=dns address=10.190.11.10
# stateful: only who may START a session towards or from the servers
/ip firewall filter
add chain=forward connection-state=established,related action=accept
add chain=forward connection-state=invalid action=drop
add chain=forward src-address=10.190.14.10 dst-address=10.190.11.10 action=accept \
    comment="the twin server in the other room"
add chain=forward src-address=10.190.14.0/24 dst-address=10.0.0.0/8 action=drop \
    comment="a server never starts a session to a tenant"
add chain=forward dst-address=10.190.14.0/24 action=jump jump-target=to-servers
# traffic from other closets arrives labelled and leaves the VRF through OUTPUT, not forward
add chain=output dst-address=10.190.14.0/24 action=jump jump-target=to-servers
add chain=to-servers connection-state=established,related action=accept
add chain=to-servers dst-address=10.190.14.10 protocol=udp dst-port=53,67,123 action=accept
add chain=to-servers dst-address=10.190.14.10 protocol=tcp dst-port=53 action=accept
add chain=to-servers src-address=10.190.11.10 dst-address=10.190.14.10 action=accept
add chain=to-servers src-address=10.101.0.0/16 dst-address=10.190.14.20 protocol=tcp \
    dst-port=443 action=accept
add chain=to-servers src-address=10.102.0.0/16 dst-address=10.190.14.20 protocol=tcp \
    dst-port=443 action=accept
add chain=to-servers src-address=10.102.0.0/16 dst-address=10.190.14.30 protocol=tcp \
    dst-port=443 action=accept
add chain=to-servers src-address=10.103.14.20 dst-address=10.190.14.30 protocol=tcp \
    dst-port=443 action=accept
add chain=to-servers action=drop comment="nothing else in"
# ===== PE-DC · step 6 · Ports: One Role Each =====
# ports live on the access switches behind this router:
# same template as ACC-CHECKIN, with the VLANs of this building
# ===== PE-DC · step 9 · Passengers: Adding a Whole Tenant =====
/interface bridge vlan add bridge=br-access vlan-ids=107,117 \
    tagged=br-access,sfp-sfpplus3
/interface vlan
add name=vl107 interface=br-access vlan-id=107 comment=PAX
add name=vl117 interface=br-access vlan-id=117 comment=AP-MGMT
/ip vrf
add name=PAX interfaces=vl107,vl117
/ip address
add address=10.107.0.1/20 interface=vl107
add address=10.107.114.1/24 interface=vl117
/routing bgp vpn
add name=PAX instance=fabric vrf=PAX route-distinguisher=10.255.0.14:107 \
    label-allocation-policy=per-vrf export.redistribute=connected \
    export.route-targets=65010:107 import.route-targets=65010:107
/ip dhcp-relay
add name=relay107 interface=vl107 dhcp-server=10.107.114.10 dhcp-server-vrf=PAX \
    local-address=10.107.0.1 disabled=no
/ip firewall filter
add chain=forward src-address=10.107.0.0/20 dst-address=10.107.114.10 protocol=udp \
    dst-port=53 action=accept
add chain=forward src-address=10.107.0.0/20 dst-address=10.0.0.0/8 action=drop \
    comment="passengers reach a name server and the internet"
# ===== PE-DC · step 10 · Fences Inside a Tenant =====
/ip firewall filter
add chain=forward src-address=10.102.14.0/24 dst-address=10.102.0.0/16 action=drop \
    comment="a desk never sees a desk in another building"
add chain=forward src-address=10.104.14.30 dst-address=10.104.0.0/16 action=accept \
    comment="the recorder pulls the streams"
add chain=forward src-address=10.104.114.40 dst-address=10.104.0.0/16 action=accept
add chain=forward src-address=10.104.14.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.14.0/24 action=drop comment="cameras only answer"
add chain=forward src-address=10.104.114.0/24 dst-address=10.104.114.40 protocol=tcp \
    dst-port=443 action=accept
add chain=forward src-address=10.104.114.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.104.114.0/24 action=drop \
    comment="doors: their server and the clock"
add chain=forward src-address=10.103.14.20 dst-address=10.103.13.0/24 action=accept
add chain=forward src-address=10.103.14.20 dst-address=10.190.14.30 protocol=tcp \
    dst-port=443 action=accept
add chain=forward src-address=10.103.14.20 dst-address-list=dns protocol=udp \
    dst-port=53,123 action=accept
add chain=forward src-address=10.103.114.0/24 dst-address-list=dns protocol=udp \
    dst-port=123 action=accept
add chain=forward src-address=10.103.0.0/16 action=drop comment="nothing else leaves OT"
# the police bring their own router; we carry them to it and no further
/ip route add dst-address=0.0.0.0/0 gateway=10.106.14.2@STATE routing-table=STATE
/routing bgp vpn set [find name=STATE] export.redistribute=connected,static
# ===== PE-DC · step 11 · Protecting the Infrastructure =====
/interface list add name=FABRIC
/interface list member
add list=FABRIC interface=sfp-sfpplus1
add list=FABRIC interface=sfp-sfpplus2
/interface bridge vlan add bridge=br-access vlan-ids=98 tagged=br-access,sfp-sfpplus3
/interface vlan add name=vl98 interface=br-access vlan-id=98 comment="access switch mgmt"
/ip address add address=10.255.114.1/28 interface=vl98
/routing ospf interface-template add area=backbone interfaces=vl98 passive
/interface bridge vlan add bridge=br-access vlan-ids=99 tagged=br-access,sfp-sfpplus3
/interface vlan add name=vl99 interface=br-access vlan-id=99 comment=NOC
/ip address add address=10.255.99.1/24 interface=vl99
/routing ospf interface-template add area=backbone interfaces=vl99 passive
# the only login prompt is SSH in the main table, which no tenant can reach
/ip service set ssh address=10.255.99.0/24
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20 secret="********"
/user aaa set use-radius=yes
/ip firewall filter
# to the router itself: the fabric and the NOC. A tenant gets DHCP and a ping, nothing else
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=lo action=accept
add chain=input in-interface-list=FABRIC src-address=10.255.0.0/16 action=accept
add chain=input in-interface=vl99 src-address=10.255.99.0/24 action=accept
add chain=input protocol=udp dst-port=67 action=accept
add chain=input protocol=icmp limit=50,100:packet action=accept
add chain=input action=drop
# ===== PE-DC · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
# ===== EDGE1 · step 7 · Two Exits, One per Kind of Traffic =====
/system identity set name=EDGE1
/ip address add address=198.51.100.2/29 interface=ether1 comment="WAN ISP-A"
# the default hangs off two addresses beyond the ISP, not off its gateway
/ip route
add dst-address=9.9.9.9/32 gateway=198.51.100.1 scope=10
add dst-address=1.1.1.1/32 gateway=198.51.100.1 scope=10
add dst-address=0.0.0.0/0 gateway=9.9.9.9 distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1 distance=2 target-scope=11 check-gateway=ping
/interface vlan
add name=core-ops interface=sfp-sfpplus1 vlan-id=301
add name=core-cupps interface=sfp-sfpplus1 vlan-id=302
add name=core-retail interface=sfp-sfpplus1 vlan-id=305
add name=core-services interface=sfp-sfpplus1 vlan-id=390
/ip vrf
add name=OPS interfaces=core-ops
add name=CUPPS interfaces=core-cupps
add name=RETAIL interfaces=core-retail
add name=SERVICES interfaces=core-services
/ip address
add address=10.255.2.1/31 interface=core-ops
add address=10.255.2.3/31 interface=core-cupps
add address=10.255.2.5/31 interface=core-retail
add address=10.255.2.9/31 interface=core-services
# --- second script, a few seconds later: the VRF tables appear when the first one ends
# @main: the next hop is in the internet table, the route is in the tenant's
/ip route
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=OPS \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=OPS \
    distance=2 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=CUPPS \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=CUPPS \
    distance=2 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=RETAIL \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=RETAIL \
    distance=2 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=SERVICES \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=SERVICES \
    distance=2 target-scope=11 check-gateway=ping
# an unknown internal address must not follow the default to the ISP
add dst-address=10.0.0.0/8 blackhole routing-table=OPS
add dst-address=172.16.0.0/12 blackhole routing-table=OPS
add dst-address=192.168.0.0/16 blackhole routing-table=OPS
add dst-address=10.0.0.0/8 blackhole routing-table=CUPPS
add dst-address=172.16.0.0/12 blackhole routing-table=CUPPS
add dst-address=192.168.0.0/16 blackhole routing-table=CUPPS
add dst-address=10.0.0.0/8 blackhole routing-table=RETAIL
add dst-address=172.16.0.0/12 blackhole routing-table=RETAIL
add dst-address=192.168.0.0/16 blackhole routing-table=RETAIL
add dst-address=10.0.0.0/8 blackhole routing-table=SERVICES
add dst-address=172.16.0.0/12 blackhole routing-table=SERVICES
add dst-address=192.168.0.0/16 blackhole routing-table=SERVICES
/routing bgp instance
add name=OPS as=65020 router-id=10.255.0.21 vrf=OPS
add name=CUPPS as=65020 router-id=10.255.0.21 vrf=CUPPS
add name=RETAIL as=65020 router-id=10.255.0.21 vrf=RETAIL
add name=SERVICES as=65020 router-id=10.255.0.21 vrf=SERVICES
/routing bgp connection
add name=core-ops instance=OPS remote.address=10.255.2.0 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
add name=core-cupps instance=CUPPS remote.address=10.255.2.2 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
add name=core-retail instance=RETAIL remote.address=10.255.2.4 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
add name=core-services instance=SERVICES remote.address=10.255.2.8 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
# ===== EDGE1 · step 8 · NAT and a Zone per Tenant =====
# replies come back in the main table: a mark puts them into the right VRF again
/ip firewall mangle
add chain=prerouting connection-state=new in-interface=OPS \
    action=mark-connection new-connection-mark=OPS passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=OPS \
    action=mark-routing new-routing-mark=OPS passthrough=no
add chain=prerouting connection-state=new in-interface=CUPPS \
    action=mark-connection new-connection-mark=CUPPS passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=CUPPS \
    action=mark-routing new-routing-mark=CUPPS passthrough=no
add chain=prerouting connection-state=new in-interface=RETAIL \
    action=mark-connection new-connection-mark=RETAIL passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=RETAIL \
    action=mark-routing new-routing-mark=RETAIL passthrough=no
add chain=prerouting connection-state=new in-interface=SERVICES \
    action=mark-connection new-connection-mark=SERVICES passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=SERVICES \
    action=mark-routing new-routing-mark=SERVICES passthrough=no
/ip firewall nat add chain=srcnat out-interface=ether1 action=masquerade
/ip firewall filter
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=ether1 action=drop comment="nothing starts on the WAN"
add chain=input src-address=10.255.2.0/27 protocol=tcp dst-port=179 action=accept
add chain=input src-address=10.255.2.0/27 protocol=icmp action=accept
add chain=input action=drop comment="tenants never talk to the edge itself"
add chain=forward connection-state=established,related action=accept
add chain=forward connection-state=invalid action=drop
add chain=forward in-interface=OPS out-interface=ether1 \
    src-address=10.101.0.0/16 action=accept
add chain=forward in-interface=CUPPS out-interface=ether1 \
    src-address=10.102.0.0/16 protocol=tcp dst-port=443 action=accept
add chain=forward in-interface=CUPPS out-interface=ether1 \
    src-address=10.102.0.0/16 protocol=udp dst-port=500,4500 action=accept
add chain=forward in-interface=RETAIL out-interface=ether1 \
    src-address=10.105.0.0/16 protocol=tcp dst-port=443 action=accept
add chain=forward in-interface=SERVICES out-interface=ether1 \
    src-address=10.190.0.0/16 protocol=tcp dst-port=80,443 action=accept
add chain=forward in-interface=SERVICES out-interface=ether1 \
    src-address=10.190.0.0/16 protocol=udp dst-port=53,123 action=accept
add chain=forward action=drop comment="everything else, in every direction"
# ===== EDGE1 · step 9 · Passengers: Adding a Whole Tenant =====
/interface vlan
add name=core-pax interface=sfp-sfpplus1 vlan-id=307
/ip vrf
add name=PAX interfaces=core-pax
/ip address
add address=10.255.2.7/31 interface=core-pax
# --- second script, a few seconds later: the VRF tables appear when the first one ends
# @main: the next hop is in the internet table, the route is in the tenant's
/ip route
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=PAX \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=PAX \
    distance=2 target-scope=11 check-gateway=ping
# an unknown internal address must not follow the default to the ISP
add dst-address=10.0.0.0/8 blackhole routing-table=PAX
add dst-address=172.16.0.0/12 blackhole routing-table=PAX
add dst-address=192.168.0.0/16 blackhole routing-table=PAX
/routing bgp instance
add name=PAX as=65020 router-id=10.255.0.21 vrf=PAX
/routing bgp connection
add name=core-pax instance=PAX remote.address=10.255.2.6 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
# replies come back in the main table: a mark puts them into the right VRF again
/ip firewall mangle
add chain=prerouting connection-state=new in-interface=PAX \
    action=mark-connection new-connection-mark=PAX passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=PAX \
    action=mark-routing new-routing-mark=PAX passthrough=no
# eight addresses for thousands of phones; must sit above the masquerade rule
/ip firewall nat add chain=srcnat src-address=10.107.0.0/16 out-interface=ether1 \
    action=src-nat to-addresses=198.51.100.16-198.51.100.23 place-before=0
# unanswered traffic to the pool stops here instead of bouncing back to the ISP
/ip route add dst-address=198.51.100.16/29 blackhole
/ip firewall filter
# no mail from phones, and no phone takes more than its share of the ports
add chain=forward in-interface=PAX protocol=tcp dst-port=25 action=drop \
    place-before=[find comment~"everything else"]
add chain=forward in-interface=PAX protocol=tcp connection-limit=1000,32 action=drop \
    place-before=[find comment~"everything else"]
add chain=forward in-interface=PAX out-interface=ether1 \
    src-address=10.107.0.0/16 action=accept \
    place-before=[find comment~"everything else"]
/queue simple add name=pax target=core-pax max-limit=100M/200M
# ===== EDGE1 · step 11 · Protecting the Infrastructure =====
/interface vlan add name=mgmt399 interface=sfp-sfpplus1 vlan-id=399
/ip vrf add name=MGMT interfaces=mgmt399
/ip address add address=10.255.2.31/31 interface=mgmt399
# --- second script, a few seconds later: the VRF tables appear when the first one ends
/ip route add dst-address=10.255.99.0/24 gateway=10.255.2.30@MGMT routing-table=MGMT
# the only login prompt is SSH, in the management VRF
/ip service set ssh address=10.255.99.0/24 vrf=MGMT
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20@MGMT secret="********"
/user aaa set use-radius=yes
/ip firewall filter
add chain=input in-interface=MGMT src-address=10.255.99.0/24 action=accept \
    place-before=[find comment~"tenants never"]
# ===== EDGE1 · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes vrf=MGMT servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10 vrf=MGMT
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
# ===== EDGE2 · step 7 · Two Exits, One per Kind of Traffic =====
/system identity set name=EDGE2
/ip address add address=203.0.113.2/29 interface=ether1 comment="WAN ISP-B"
# the default hangs off two addresses beyond the ISP, not off its gateway
/ip route
add dst-address=9.9.9.9/32 gateway=203.0.113.1 scope=10
add dst-address=1.1.1.1/32 gateway=203.0.113.1 scope=10
add dst-address=0.0.0.0/0 gateway=9.9.9.9 distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1 distance=2 target-scope=11 check-gateway=ping
/interface vlan
add name=core-ops interface=sfp-sfpplus1 vlan-id=301
add name=core-cupps interface=sfp-sfpplus1 vlan-id=302
add name=core-retail interface=sfp-sfpplus1 vlan-id=305
add name=core-services interface=sfp-sfpplus1 vlan-id=390
/ip vrf
add name=OPS interfaces=core-ops
add name=CUPPS interfaces=core-cupps
add name=RETAIL interfaces=core-retail
add name=SERVICES interfaces=core-services
/ip address
add address=10.255.3.1/31 interface=core-ops
add address=10.255.3.3/31 interface=core-cupps
add address=10.255.3.5/31 interface=core-retail
add address=10.255.3.9/31 interface=core-services
# --- second script, a few seconds later: the VRF tables appear when the first one ends
# @main: the next hop is in the internet table, the route is in the tenant's
/ip route
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=OPS \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=OPS \
    distance=2 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=CUPPS \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=CUPPS \
    distance=2 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=RETAIL \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=RETAIL \
    distance=2 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=SERVICES \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=SERVICES \
    distance=2 target-scope=11 check-gateway=ping
# an unknown internal address must not follow the default to the ISP
add dst-address=10.0.0.0/8 blackhole routing-table=OPS
add dst-address=172.16.0.0/12 blackhole routing-table=OPS
add dst-address=192.168.0.0/16 blackhole routing-table=OPS
add dst-address=10.0.0.0/8 blackhole routing-table=CUPPS
add dst-address=172.16.0.0/12 blackhole routing-table=CUPPS
add dst-address=192.168.0.0/16 blackhole routing-table=CUPPS
add dst-address=10.0.0.0/8 blackhole routing-table=RETAIL
add dst-address=172.16.0.0/12 blackhole routing-table=RETAIL
add dst-address=192.168.0.0/16 blackhole routing-table=RETAIL
add dst-address=10.0.0.0/8 blackhole routing-table=SERVICES
add dst-address=172.16.0.0/12 blackhole routing-table=SERVICES
add dst-address=192.168.0.0/16 blackhole routing-table=SERVICES
/routing bgp instance
add name=OPS as=65020 router-id=10.255.0.22 vrf=OPS
add name=CUPPS as=65020 router-id=10.255.0.22 vrf=CUPPS
add name=RETAIL as=65020 router-id=10.255.0.22 vrf=RETAIL
add name=SERVICES as=65020 router-id=10.255.0.22 vrf=SERVICES
/routing bgp connection
add name=core-ops instance=OPS remote.address=10.255.3.0 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
add name=core-cupps instance=CUPPS remote.address=10.255.3.2 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
add name=core-retail instance=RETAIL remote.address=10.255.3.4 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
add name=core-services instance=SERVICES remote.address=10.255.3.8 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
# ===== EDGE2 · step 8 · NAT and a Zone per Tenant =====
# replies come back in the main table: a mark puts them into the right VRF again
/ip firewall mangle
add chain=prerouting connection-state=new in-interface=OPS \
    action=mark-connection new-connection-mark=OPS passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=OPS \
    action=mark-routing new-routing-mark=OPS passthrough=no
add chain=prerouting connection-state=new in-interface=CUPPS \
    action=mark-connection new-connection-mark=CUPPS passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=CUPPS \
    action=mark-routing new-routing-mark=CUPPS passthrough=no
add chain=prerouting connection-state=new in-interface=RETAIL \
    action=mark-connection new-connection-mark=RETAIL passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=RETAIL \
    action=mark-routing new-routing-mark=RETAIL passthrough=no
add chain=prerouting connection-state=new in-interface=SERVICES \
    action=mark-connection new-connection-mark=SERVICES passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=SERVICES \
    action=mark-routing new-routing-mark=SERVICES passthrough=no
/ip firewall nat add chain=srcnat out-interface=ether1 action=masquerade
/ip firewall filter
add chain=input connection-state=established,related action=accept
add chain=input connection-state=invalid action=drop
add chain=input in-interface=ether1 action=drop comment="nothing starts on the WAN"
add chain=input src-address=10.255.3.0/27 protocol=tcp dst-port=179 action=accept
add chain=input src-address=10.255.3.0/27 protocol=icmp action=accept
add chain=input action=drop comment="tenants never talk to the edge itself"
add chain=forward connection-state=established,related action=accept
add chain=forward connection-state=invalid action=drop
add chain=forward in-interface=OPS out-interface=ether1 \
    src-address=10.101.0.0/16 action=accept
add chain=forward in-interface=CUPPS out-interface=ether1 \
    src-address=10.102.0.0/16 protocol=tcp dst-port=443 action=accept
add chain=forward in-interface=CUPPS out-interface=ether1 \
    src-address=10.102.0.0/16 protocol=udp dst-port=500,4500 action=accept
add chain=forward in-interface=RETAIL out-interface=ether1 \
    src-address=10.105.0.0/16 protocol=tcp dst-port=443 action=accept
add chain=forward in-interface=SERVICES out-interface=ether1 \
    src-address=10.190.0.0/16 protocol=tcp dst-port=80,443 action=accept
add chain=forward in-interface=SERVICES out-interface=ether1 \
    src-address=10.190.0.0/16 protocol=udp dst-port=53,123 action=accept
add chain=forward action=drop comment="everything else, in every direction"
# ===== EDGE2 · step 9 · Passengers: Adding a Whole Tenant =====
/interface vlan
add name=core-pax interface=sfp-sfpplus1 vlan-id=307
/ip vrf
add name=PAX interfaces=core-pax
/ip address
add address=10.255.3.7/31 interface=core-pax
# --- second script, a few seconds later: the VRF tables appear when the first one ends
# @main: the next hop is in the internet table, the route is in the tenant's
/ip route
add dst-address=0.0.0.0/0 gateway=9.9.9.9@main routing-table=PAX \
    distance=1 target-scope=11 check-gateway=ping
add dst-address=0.0.0.0/0 gateway=1.1.1.1@main routing-table=PAX \
    distance=2 target-scope=11 check-gateway=ping
# an unknown internal address must not follow the default to the ISP
add dst-address=10.0.0.0/8 blackhole routing-table=PAX
add dst-address=172.16.0.0/12 blackhole routing-table=PAX
add dst-address=192.168.0.0/16 blackhole routing-table=PAX
/routing bgp instance
add name=PAX as=65020 router-id=10.255.0.22 vrf=PAX
/routing bgp connection
add name=core-pax instance=PAX remote.address=10.255.3.6 .as=65010 \
    local.role=ebgp output.default-originate=if-installed tcp-md5-key="********"
# replies come back in the main table: a mark puts them into the right VRF again
/ip firewall mangle
add chain=prerouting connection-state=new in-interface=PAX \
    action=mark-connection new-connection-mark=PAX passthrough=no
add chain=prerouting in-interface=ether1 connection-mark=PAX \
    action=mark-routing new-routing-mark=PAX passthrough=no
# eight addresses for thousands of phones; must sit above the masquerade rule
/ip firewall nat add chain=srcnat src-address=10.107.0.0/16 out-interface=ether1 \
    action=src-nat to-addresses=203.0.113.16-203.0.113.23 \
    place-before=[:pick [find chain=srcnat] 0]
# unanswered traffic to the pool stops here instead of bouncing back to the ISP
/ip route add dst-address=203.0.113.16/29 blackhole
/ip firewall filter
# no mail from phones, and no phone takes more than its share of the ports
add chain=forward in-interface=PAX protocol=tcp dst-port=25 action=drop \
    place-before=[find comment~"everything else"]
add chain=forward in-interface=PAX protocol=tcp connection-limit=1000,32 action=drop \
    place-before=[find comment~"everything else"]
add chain=forward in-interface=PAX out-interface=ether1 \
    src-address=10.107.0.0/16 action=accept \
    place-before=[find comment~"everything else"]
/queue simple add name=pax target=core-pax max-limit=300M/700M
# ===== EDGE2 · step 11 · Protecting the Infrastructure =====
/interface vlan add name=mgmt399 interface=sfp-sfpplus1 vlan-id=399
/ip vrf add name=MGMT interfaces=mgmt399
/ip address add address=10.255.3.31/31 interface=mgmt399
# --- second script, a few seconds later: the VRF tables appear when the first one ends
/ip route add dst-address=10.255.99.0/24 gateway=10.255.3.30@MGMT routing-table=MGMT
# the only login prompt is SSH, in the management VRF
/ip service set ssh address=10.255.99.0/24 vrf=MGMT
/ip service disable [find where !dynamic && name!="ssh"]
/ip ssh set strong-crypto=yes
# RouterOS also listens below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
# a sealed-envelope account instead of the well-known one
/user add name=breakglass group=full password="********"
/user disable admin
/radius add service=login address=10.255.99.20@MGMT secret="********"
/user aaa set use-radius=yes
/ip firewall filter
add chain=input in-interface=MGMT src-address=10.255.99.0/24 action=accept \
    place-before=[find comment~"tenants never"]
# ===== EDGE2 · step 12 · Evidence =====
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes vrf=MGMT servers=10.255.99.5
/system logging action add name=noc target=remote remote=10.255.99.10 vrf=MGMT
/system logging add topics=ospf,info action=noc
/system logging add topics=bgp,info action=noc
/system logging add topics=ldp,info action=noc
/system logging add topics=netwatch action=noc
/system logging add topics=account action=noc
/system logging add topics=system action=noc
/system logging add topics=critical action=noc
