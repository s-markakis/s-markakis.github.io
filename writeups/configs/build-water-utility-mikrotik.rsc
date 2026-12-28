# Build: The Water Utility Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-water-utility.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== OT-CORE1 · step 1 · Two Cores and No Way Out =====
/system identity set name=OT-CORE1
/interface bridge add name=sw vlan-filtering=yes priority=0x1000 pvid=999 \
    frame-types=admit-only-vlan-tagged
/interface ethernet
set sfp-sfpplus3 comment="OT-CORE2, fibre route 1"
set sfp-sfpplus4 comment="OT-CORE2, fibre route 2"
# no bundle: RSTP keeps one of the two fibres ready, and the ring behind both
/interface bridge port
add bridge=sw interface=sfp-sfpplus3 pvid=999 frame-types=admit-only-vlan-tagged
add bridge=sw interface=sfp-sfpplus4 pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge vlan add bridge=sw vlan-ids=11-14,20,30,90 \
    tagged=sw,sfp-sfpplus3,sfp-sfpplus4 \
    comment=plant
# routes between the VLANs below and nowhere else: there is no default route
/interface vlan add name=vl20 interface=sw vlan-id=20 comment=SCADA
/ip address add address=10.2.0.2/24 interface=vl20
/interface vrrp add name=vr20 interface=vl20 vrid=20 version=3 priority=120 \
    preemption-mode=no group-authority=self
/ip address add address=10.2.0.1/32 interface=vr20
/interface vlan add name=vl11 interface=sw vlan-id=11 comment=CELL-INTAKE
/ip address add address=10.1.1.2/24 interface=vl11
/interface vrrp add name=vr11 interface=vl11 vrid=11 version=3 priority=120 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.1.1/32 interface=vr11
/interface vlan add name=vl12 interface=sw vlan-id=12 comment=CELL-RO
/ip address add address=10.1.2.2/24 interface=vl12
/interface vrrp add name=vr12 interface=vl12 vrid=12 version=3 priority=120 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.2.1/32 interface=vr12
/interface vlan add name=vl13 interface=sw vlan-id=13 comment=CELL-POST
/ip address add address=10.1.3.2/24 interface=vl13
/interface vrrp add name=vr13 interface=vl13 vrid=13 version=3 priority=120 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.3.1/32 interface=vr13
/interface vlan add name=vl14 interface=sw vlan-id=14 comment=CELL-POWER
/ip address add address=10.1.4.2/24 interface=vl14
/interface vrrp add name=vr14 interface=vl14 vrid=14 version=3 priority=120 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.4.1/32 interface=vr14
/interface vlan add name=vl30 interface=sw vlan-id=30 comment=OT-SITE
/ip address add address=10.3.0.2/24 interface=vl30
/interface vrrp add name=vr30 interface=vl30 vrid=30 version=3 priority=120 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.3.0.1/32 interface=vr30
/interface vlan add name=vl90 interface=sw vlan-id=90 comment=OT-MGMT
/ip address add address=10.9.0.2/24 interface=vl90
/interface vrrp add name=vr90 interface=vl90 vrid=90 version=3 priority=120 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.9.0.1/32 interface=vr90
/ip settings set send-redirects=no accept-redirects=no accept-source-route=no
/ipv6 settings set disable-ipv6=yes
# ===== OT-CORE1 · step 2 · The Ring =====
/interface ethernet set sfp-sfpplus1 comment="IE-INTAKE sfp-sfpplus1"
/interface bridge port add bridge=sw interface=sfp-sfpplus1 pvid=999 \
    frame-types=admit-only-vlan-tagged
/interface bridge vlan set [find comment=plant] \
    tagged=sw,sfp-sfpplus1,sfp-sfpplus3,sfp-sfpplus4
# ===== OT-CORE1 · step 3 · Ports: One Cell Each =====
/interface ethernet set ether1 comment="SCADA-A" disabled=no
/interface bridge port add bridge=sw interface=ether1 pvid=20 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether1 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether2 comment="operator screen 1" disabled=no
/interface bridge port add bridge=sw interface=ether2 pvid=20 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether2 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether9 comment="OT-DC1" disabled=no
/interface bridge port add bridge=sw interface=ether9 pvid=30 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether9 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether10 comment="engineering station" disabled=no
/interface bridge port add bridge=sw interface=ether10 pvid=30 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether10 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether11 comment="historian" disabled=no
/interface bridge port add bridge=sw interface=ether11 pvid=30 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether11 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether12 comment="log server" disabled=no
/interface bridge port add bridge=sw interface=ether12 pvid=30 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether12 storm-rate=1 limit-broadcasts=yes
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# ===== OT-CORE1 · step 4 · Fences Between Levels =====
/ip firewall address-list
add list=scada address=10.2.0.10
add list=scada address=10.2.0.11
add list=dcs address=10.3.0.10
add list=dcs address=10.3.0.11
add list=cells address=10.1.0.0/21
add list=site-routers address=10.6.1.1
add list=site-routers address=10.6.2.1
add list=site-routers address=10.6.3.1
add list=site-routers address=10.6.4.1
add list=site-routers address=10.6.5.1
add list=site-routers address=10.6.6.1
add list=site-routers address=10.6.7.1
add list=site-routers address=10.6.8.1
add list=site-routers address=10.6.9.1
add list=rtus address=10.6.1.2
add list=rtus address=10.6.2.2
add list=rtus address=10.6.3.2
add list=rtus address=10.6.4.2
add list=rtus address=10.6.5.2
add list=rtus address=10.6.6.2
add list=rtus address=10.6.7.2
add list=rtus address=10.6.8.2
add list=rtus address=10.6.9.2
add list=other-core address=10.1.1.3
add list=other-core address=10.1.2.3
add list=other-core address=10.1.3.3
add list=other-core address=10.1.4.3
add list=other-core address=10.2.0.3
add list=other-core address=10.3.0.3
add list=other-core address=10.9.0.3
# a machine may only send from its own network; one that lies is dropped first
/ip firewall raw
add chain=prerouting action=drop in-interface=vl11 src-address=!10.1.1.0/24
add chain=prerouting action=drop in-interface=vr11 src-address=!10.1.1.0/24
add chain=prerouting action=drop in-interface=vl12 src-address=!10.1.2.0/24
add chain=prerouting action=drop in-interface=vr12 src-address=!10.1.2.0/24
add chain=prerouting action=drop in-interface=vl13 src-address=!10.1.3.0/24
add chain=prerouting action=drop in-interface=vr13 src-address=!10.1.3.0/24
add chain=prerouting action=drop in-interface=vl14 src-address=!10.1.4.0/24
add chain=prerouting action=drop in-interface=vr14 src-address=!10.1.4.0/24
add chain=prerouting action=drop in-interface=vl20 src-address=!10.2.0.0/24
add chain=prerouting action=drop in-interface=vr20 src-address=!10.2.0.0/24
add chain=prerouting action=drop in-interface=vl30 src-address=!10.3.0.0/24
add chain=prerouting action=drop in-interface=vr30 src-address=!10.3.0.0/24
add chain=prerouting action=drop in-interface=vl90 src-address=!10.9.0.0/24
add chain=prerouting action=drop in-interface=vr90 src-address=!10.9.0.0/24
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=vrrp src-address-list=other-core
add chain=input action=accept protocol=icmp src-address=10.3.0.20
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
/ip firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept src-address-list=scada dst-address-list=cells protocol=tcp \
    dst-port=502
add chain=forward action=accept src-address-list=scada dst-address-list=rtus protocol=tcp \
    dst-port=502
add chain=forward action=accept src-address=10.2.0.0/24 dst-address-list=dcs
add chain=forward action=accept src-address=10.2.0.0/24 dst-address=10.3.0.50 protocol=tcp \
    dst-port=6514
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=cells protocol=tcp \
    dst-port=102
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=cells protocol=icmp
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=scada protocol=tcp \
    dst-port=3389
add chain=forward action=accept src-address=10.3.0.20 dst-address=10.9.0.0/24 protocol=tcp \
    dst-port=22
add chain=forward action=accept src-address=10.3.0.20 dst-address=10.255.1.6 protocol=tcp \
    dst-port=22
add chain=forward action=accept src-address-list=cells dst-address-list=dcs protocol=udp \
    dst-port=123
add chain=forward action=accept src-address=10.9.0.0/24 dst-address-list=dcs protocol=udp \
    dst-port=123,1812,1813
add chain=forward action=accept src-address=10.9.0.0/24 dst-address=10.3.0.50 protocol=udp \
    dst-port=514
add chain=forward action=accept src-address=10.3.0.30 dst-address-list=scada protocol=tcp \
    dst-port=4840
add chain=forward action=accept src-address=10.3.0.30 dst-address=10.35.1.10 protocol=tcp \
    dst-port=1433
add chain=forward action=accept src-address=10.3.0.0/24 dst-address=10.35.2.10 \
    protocol=tcp dst-port=443
add chain=forward action=accept src-address=10.3.0.50 dst-address=10.35.4.10 protocol=tcp \
    dst-port=6514
add chain=forward action=drop log=yes log-prefix=FENCE comment="nothing else passes"
# ===== OT-CORE1 · step 5 · Services the Plant Owns =====
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# ===== OT-CORE1 · step 6 · The Inner Firewall =====
/interface bridge vlan set [find comment=plant] vlan-ids=11-14,20,30,60,90
/interface ethernet set ether13 comment="FW-OT ether1" disabled=no
/interface bridge port add bridge=sw interface=ether13 pvid=60 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether13 storm-rate=1 limit-broadcasts=yes
/interface vlan add name=vl60 interface=sw vlan-id=60 comment=TRANSIT-FW
/ip address add address=10.255.1.2/29 interface=vl60
/interface vrrp add name=vr60 interface=vl60 vrid=60 version=3 priority=120 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.255.1.1/32 interface=vr60
/ip firewall address-list add list=other-core address=10.255.1.3
/ip firewall raw add chain=prerouting action=drop in-interface=vl60 \
    src-address=!10.255.1.0/29 src-address-list=!beyond-fw
/ip firewall raw add chain=prerouting action=drop in-interface=vr60 \
    src-address=!10.255.1.0/29 src-address-list=!beyond-fw
/ip firewall address-list add list=beyond-fw address=10.35.0.0/16 \
    comment="answers from the DMZ"
/ip firewall filter
add chain=forward action=accept src-address=10.255.1.6 dst-address-list=dcs protocol=udp \
    dst-port=123,1812,1813 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.255.1.6 dst-address=10.3.0.50 protocol=udp \
    dst-port=514 place-before=[find comment="nothing else passes"]
# the DMZ and nothing further: the cores have never heard of the office
/ip route add dst-address=10.35.0.0/16 gateway=10.255.1.6
# ===== OT-CORE1 · step 9 · Reservoirs over LTE =====
/ip firewall address-list
add list=beyond-fw address=10.6.0.0/16
add list=beyond-fw address=10.255.2.12/30
add list=sites address=10.6.0.0/16
add list=sites address=10.255.2.14
/ip firewall filter
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=site-routers \
    protocol=tcp dst-port=22 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.3.0.20 dst-address=10.255.2.14 protocol=tcp \
    dst-port=22 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address-list=sites dst-address-list=dcs protocol=udp \
    dst-port=123 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address-list=site-routers dst-address-list=dcs \
    protocol=udp dst-port=1812,1813 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.255.2.14 dst-address-list=dcs protocol=udp \
    dst-port=1812,1813 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address-list=site-routers dst-address=10.3.0.50 \
    protocol=udp dst-port=514 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.255.2.14 dst-address=10.3.0.50 protocol=udp \
    dst-port=514 place-before=[find comment="nothing else passes"]
/ip route
add dst-address=10.6.0.0/16 gateway=10.255.1.6
add dst-address=10.255.2.12/30 gateway=10.255.1.6
# ===== OT-CORE1 · step 10 · Vendors, for Two Hours =====
/ip firewall filter
# above "established", so that a running session ends when the window does
add chain=forward action=drop src-address=10.35.3.10 src-address-list=!vendor-window \
    comment="the window is shut" place-before=0
add chain=forward action=accept src-address=10.35.3.10 dst-address=10.3.0.20 protocol=tcp \
    dst-port=3389 place-before=[find comment="nothing else passes"]
# to open it, on both cores. It shuts by itself, and a reboot shuts it too:
# /ip firewall address-list add list=vendor-window address=10.35.3.10 timeout=2h
# ===== OT-CORE1 · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.9.0.2 secret="********"
add service=login address=10.3.0.11 src-address=10.9.0.2 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== OT-CORE1 · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 src-address=10.9.0.2
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
/interface ethernet set ether14 comment="Modbus sensor, listens only" disabled=no
/interface ethernet switch port set sfp-sfpplus1 mirror-ingress=yes mirror-egress=yes
/interface ethernet switch set switch1 mirror-target=ether14
# ===== OT-CORE2 · step 1 · Two Cores and No Way Out =====
/system identity set name=OT-CORE2
/interface bridge add name=sw vlan-filtering=yes priority=0x2000 pvid=999 \
    frame-types=admit-only-vlan-tagged
/interface ethernet
set sfp-sfpplus3 comment="OT-CORE1, fibre route 1"
set sfp-sfpplus4 comment="OT-CORE1, fibre route 2"
# no bundle: RSTP keeps one of the two fibres ready, and the ring behind both
/interface bridge port
add bridge=sw interface=sfp-sfpplus3 pvid=999 frame-types=admit-only-vlan-tagged
add bridge=sw interface=sfp-sfpplus4 pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge vlan add bridge=sw vlan-ids=11-14,20,30,90 \
    tagged=sw,sfp-sfpplus3,sfp-sfpplus4 \
    comment=plant
# routes between the VLANs below and nowhere else: there is no default route
/interface vlan add name=vl20 interface=sw vlan-id=20 comment=SCADA
/ip address add address=10.2.0.3/24 interface=vl20
/interface vrrp add name=vr20 interface=vl20 vrid=20 version=3 priority=110 \
    preemption-mode=no group-authority=self
/ip address add address=10.2.0.1/32 interface=vr20
/interface vlan add name=vl11 interface=sw vlan-id=11 comment=CELL-INTAKE
/ip address add address=10.1.1.3/24 interface=vl11
/interface vrrp add name=vr11 interface=vl11 vrid=11 version=3 priority=110 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.1.1/32 interface=vr11
/interface vlan add name=vl12 interface=sw vlan-id=12 comment=CELL-RO
/ip address add address=10.1.2.3/24 interface=vl12
/interface vrrp add name=vr12 interface=vl12 vrid=12 version=3 priority=110 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.2.1/32 interface=vr12
/interface vlan add name=vl13 interface=sw vlan-id=13 comment=CELL-POST
/ip address add address=10.1.3.3/24 interface=vl13
/interface vrrp add name=vr13 interface=vl13 vrid=13 version=3 priority=110 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.3.1/32 interface=vr13
/interface vlan add name=vl14 interface=sw vlan-id=14 comment=CELL-POWER
/ip address add address=10.1.4.3/24 interface=vl14
/interface vrrp add name=vr14 interface=vl14 vrid=14 version=3 priority=110 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.1.4.1/32 interface=vr14
/interface vlan add name=vl30 interface=sw vlan-id=30 comment=OT-SITE
/ip address add address=10.3.0.3/24 interface=vl30
/interface vrrp add name=vr30 interface=vl30 vrid=30 version=3 priority=110 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.3.0.1/32 interface=vr30
/interface vlan add name=vl90 interface=sw vlan-id=90 comment=OT-MGMT
/ip address add address=10.9.0.3/24 interface=vl90
/interface vrrp add name=vr90 interface=vl90 vrid=90 version=3 priority=110 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.9.0.1/32 interface=vr90
/ip settings set send-redirects=no accept-redirects=no accept-source-route=no
/ipv6 settings set disable-ipv6=yes
# ===== OT-CORE2 · step 2 · The Ring =====
/interface ethernet set sfp-sfpplus1 comment="IE-POWER sfp-sfpplus2"
/interface bridge port add bridge=sw interface=sfp-sfpplus1 pvid=999 \
    frame-types=admit-only-vlan-tagged
/interface bridge vlan set [find comment=plant] \
    tagged=sw,sfp-sfpplus1,sfp-sfpplus3,sfp-sfpplus4
# ===== OT-CORE2 · step 3 · Ports: One Cell Each =====
/interface ethernet set ether1 comment="SCADA-B" disabled=no
/interface bridge port add bridge=sw interface=ether1 pvid=20 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether1 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether2 comment="operator screen 2" disabled=no
/interface bridge port add bridge=sw interface=ether2 pvid=20 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether2 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether9 comment="OT-DC2" disabled=no
/interface bridge port add bridge=sw interface=ether9 pvid=30 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether9 storm-rate=1 limit-broadcasts=yes
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# ===== OT-CORE2 · step 4 · Fences Between Levels =====
/ip firewall address-list
add list=scada address=10.2.0.10
add list=scada address=10.2.0.11
add list=dcs address=10.3.0.10
add list=dcs address=10.3.0.11
add list=cells address=10.1.0.0/21
add list=site-routers address=10.6.1.1
add list=site-routers address=10.6.2.1
add list=site-routers address=10.6.3.1
add list=site-routers address=10.6.4.1
add list=site-routers address=10.6.5.1
add list=site-routers address=10.6.6.1
add list=site-routers address=10.6.7.1
add list=site-routers address=10.6.8.1
add list=site-routers address=10.6.9.1
add list=rtus address=10.6.1.2
add list=rtus address=10.6.2.2
add list=rtus address=10.6.3.2
add list=rtus address=10.6.4.2
add list=rtus address=10.6.5.2
add list=rtus address=10.6.6.2
add list=rtus address=10.6.7.2
add list=rtus address=10.6.8.2
add list=rtus address=10.6.9.2
add list=other-core address=10.1.1.2
add list=other-core address=10.1.2.2
add list=other-core address=10.1.3.2
add list=other-core address=10.1.4.2
add list=other-core address=10.2.0.2
add list=other-core address=10.3.0.2
add list=other-core address=10.9.0.2
# a machine may only send from its own network; one that lies is dropped first
/ip firewall raw
add chain=prerouting action=drop in-interface=vl11 src-address=!10.1.1.0/24
add chain=prerouting action=drop in-interface=vr11 src-address=!10.1.1.0/24
add chain=prerouting action=drop in-interface=vl12 src-address=!10.1.2.0/24
add chain=prerouting action=drop in-interface=vr12 src-address=!10.1.2.0/24
add chain=prerouting action=drop in-interface=vl13 src-address=!10.1.3.0/24
add chain=prerouting action=drop in-interface=vr13 src-address=!10.1.3.0/24
add chain=prerouting action=drop in-interface=vl14 src-address=!10.1.4.0/24
add chain=prerouting action=drop in-interface=vr14 src-address=!10.1.4.0/24
add chain=prerouting action=drop in-interface=vl20 src-address=!10.2.0.0/24
add chain=prerouting action=drop in-interface=vr20 src-address=!10.2.0.0/24
add chain=prerouting action=drop in-interface=vl30 src-address=!10.3.0.0/24
add chain=prerouting action=drop in-interface=vr30 src-address=!10.3.0.0/24
add chain=prerouting action=drop in-interface=vl90 src-address=!10.9.0.0/24
add chain=prerouting action=drop in-interface=vr90 src-address=!10.9.0.0/24
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=vrrp src-address-list=other-core
add chain=input action=accept protocol=icmp src-address=10.3.0.20
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
/ip firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept src-address-list=scada dst-address-list=cells protocol=tcp \
    dst-port=502
add chain=forward action=accept src-address-list=scada dst-address-list=rtus protocol=tcp \
    dst-port=502
add chain=forward action=accept src-address=10.2.0.0/24 dst-address-list=dcs
add chain=forward action=accept src-address=10.2.0.0/24 dst-address=10.3.0.50 protocol=tcp \
    dst-port=6514
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=cells protocol=tcp \
    dst-port=102
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=cells protocol=icmp
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=scada protocol=tcp \
    dst-port=3389
add chain=forward action=accept src-address=10.3.0.20 dst-address=10.9.0.0/24 protocol=tcp \
    dst-port=22
add chain=forward action=accept src-address=10.3.0.20 dst-address=10.255.1.6 protocol=tcp \
    dst-port=22
add chain=forward action=accept src-address-list=cells dst-address-list=dcs protocol=udp \
    dst-port=123
add chain=forward action=accept src-address=10.9.0.0/24 dst-address-list=dcs protocol=udp \
    dst-port=123,1812,1813
add chain=forward action=accept src-address=10.9.0.0/24 dst-address=10.3.0.50 protocol=udp \
    dst-port=514
add chain=forward action=accept src-address=10.3.0.30 dst-address-list=scada protocol=tcp \
    dst-port=4840
add chain=forward action=accept src-address=10.3.0.30 dst-address=10.35.1.10 protocol=tcp \
    dst-port=1433
add chain=forward action=accept src-address=10.3.0.0/24 dst-address=10.35.2.10 \
    protocol=tcp dst-port=443
add chain=forward action=accept src-address=10.3.0.50 dst-address=10.35.4.10 protocol=tcp \
    dst-port=6514
add chain=forward action=drop log=yes log-prefix=FENCE comment="nothing else passes"
# ===== OT-CORE2 · step 5 · Services the Plant Owns =====
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# ===== OT-CORE2 · step 6 · The Inner Firewall =====
/interface bridge vlan set [find comment=plant] vlan-ids=11-14,20,30,60,90
/interface vlan add name=vl60 interface=sw vlan-id=60 comment=TRANSIT-FW
/ip address add address=10.255.1.3/29 interface=vl60
/interface vrrp add name=vr60 interface=vl60 vrid=60 version=3 priority=110 \
    preemption-mode=no group-authority=vr20
/ip address add address=10.255.1.1/32 interface=vr60
/ip firewall address-list add list=other-core address=10.255.1.2
/ip firewall raw add chain=prerouting action=drop in-interface=vl60 \
    src-address=!10.255.1.0/29 src-address-list=!beyond-fw
/ip firewall raw add chain=prerouting action=drop in-interface=vr60 \
    src-address=!10.255.1.0/29 src-address-list=!beyond-fw
/ip firewall address-list add list=beyond-fw address=10.35.0.0/16 \
    comment="answers from the DMZ"
/ip firewall filter
add chain=forward action=accept src-address=10.255.1.6 dst-address-list=dcs protocol=udp \
    dst-port=123,1812,1813 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.255.1.6 dst-address=10.3.0.50 protocol=udp \
    dst-port=514 place-before=[find comment="nothing else passes"]
# the DMZ and nothing further: the cores have never heard of the office
/ip route add dst-address=10.35.0.0/16 gateway=10.255.1.6
# ===== OT-CORE2 · step 9 · Reservoirs over LTE =====
/ip firewall address-list
add list=beyond-fw address=10.6.0.0/16
add list=beyond-fw address=10.255.2.12/30
add list=sites address=10.6.0.0/16
add list=sites address=10.255.2.14
/ip firewall filter
add chain=forward action=accept src-address=10.3.0.20 dst-address-list=site-routers \
    protocol=tcp dst-port=22 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.3.0.20 dst-address=10.255.2.14 protocol=tcp \
    dst-port=22 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address-list=sites dst-address-list=dcs protocol=udp \
    dst-port=123 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address-list=site-routers dst-address-list=dcs \
    protocol=udp dst-port=1812,1813 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.255.2.14 dst-address-list=dcs protocol=udp \
    dst-port=1812,1813 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address-list=site-routers dst-address=10.3.0.50 \
    protocol=udp dst-port=514 place-before=[find comment="nothing else passes"]
add chain=forward action=accept src-address=10.255.2.14 dst-address=10.3.0.50 protocol=udp \
    dst-port=514 place-before=[find comment="nothing else passes"]
/ip route
add dst-address=10.6.0.0/16 gateway=10.255.1.6
add dst-address=10.255.2.12/30 gateway=10.255.1.6
# ===== OT-CORE2 · step 10 · Vendors, for Two Hours =====
/ip firewall filter
# above "established", so that a running session ends when the window does
add chain=forward action=drop src-address=10.35.3.10 src-address-list=!vendor-window \
    comment="the window is shut" place-before=0
add chain=forward action=accept src-address=10.35.3.10 dst-address=10.3.0.20 protocol=tcp \
    dst-port=3389 place-before=[find comment="nothing else passes"]
# to open it, on both cores. It shuts by itself, and a reboot shuts it too:
# /ip firewall address-list add list=vendor-window address=10.35.3.10 timeout=2h
# ===== OT-CORE2 · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.9.0.3 secret="********"
add service=login address=10.3.0.11 src-address=10.9.0.3 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== OT-CORE2 · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 src-address=10.9.0.3
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
/interface ethernet set ether10 comment="Modbus sensor, listens only" disabled=no
/interface ethernet switch port set sfp-sfpplus1 mirror-ingress=yes mirror-egress=yes
/interface ethernet switch set switch1 mirror-target=ether10
# ===== IE-INTAKE · step 2 · The Ring =====
/system identity set name=IE-INTAKE
/interface ethernet
set sfp-sfpplus1 comment="OT-CORE1 sfp-sfpplus1"
set sfp-sfpplus2 comment="IE-RO sfp-sfpplus1"
/interface bridge add name=sw vlan-filtering=yes pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge port
add bridge=sw interface=sfp-sfpplus1 pvid=999 frame-types=admit-only-vlan-tagged
add bridge=sw interface=sfp-sfpplus2 pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge vlan
add bridge=sw vlan-ids=11-14,20,30 tagged=sfp-sfpplus1,sfp-sfpplus2 comment=plant
add bridge=sw vlan-ids=90 tagged=sw,sfp-sfpplus1,sfp-sfpplus2 comment=management
/interface vlan add name=vl90 interface=sw vlan-id=90 \
    comment="management only; this switch does not route"
/ip address add address=10.9.0.11/24 interface=vl90
/ip route add dst-address=0.0.0.0/0 gateway=10.9.0.1
/ip settings set ip-forward=no
/ipv6 settings set disable-ipv6=yes
# ===== IE-INTAKE · step 3 · Ports: One Cell Each =====
/interface ethernet set ether1 comment="CELL-INTAKE PLC" disabled=no
/interface bridge port add bridge=sw interface=ether1 pvid=11 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether1 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether2 comment="CELL-INTAKE remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether2 pvid=11 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether2 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether3 comment="CELL-INTAKE remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether3 pvid=11 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether3 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether4 comment="CELL-INTAKE remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether4 pvid=11 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether4 storm-rate=1 limit-broadcasts=yes
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# ===== IE-INTAKE · step 5 · Services the Plant Owns =====
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# ===== IE-INTAKE · step 6 · The Inner Firewall =====
/interface bridge vlan set [find comment=plant] vlan-ids=11-14,20,30,60
# ===== IE-INTAKE · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.9.0.11 secret="********"
add service=login address=10.3.0.11 src-address=10.9.0.11 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== IE-INTAKE · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 \
    src-address=10.9.0.11
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
# ===== IE-RO · step 2 · The Ring =====
/system identity set name=IE-RO
/interface ethernet
set sfp-sfpplus1 comment="IE-INTAKE sfp-sfpplus2"
set sfp-sfpplus2 comment="IE-POST sfp-sfpplus1"
/interface bridge add name=sw vlan-filtering=yes pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge port
add bridge=sw interface=sfp-sfpplus1 pvid=999 frame-types=admit-only-vlan-tagged
add bridge=sw interface=sfp-sfpplus2 pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge vlan
add bridge=sw vlan-ids=11-14,20,30 tagged=sfp-sfpplus1,sfp-sfpplus2 comment=plant
add bridge=sw vlan-ids=90 tagged=sw,sfp-sfpplus1,sfp-sfpplus2 comment=management
/interface vlan add name=vl90 interface=sw vlan-id=90 \
    comment="management only; this switch does not route"
/ip address add address=10.9.0.12/24 interface=vl90
/ip route add dst-address=0.0.0.0/0 gateway=10.9.0.1
/ip settings set ip-forward=no
/ipv6 settings set disable-ipv6=yes
# ===== IE-RO · step 3 · Ports: One Cell Each =====
/interface ethernet set ether1 comment="CELL-RO PLC" disabled=no
/interface bridge port add bridge=sw interface=ether1 pvid=12 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether1 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether2 comment="CELL-RO remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether2 pvid=12 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether2 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether3 comment="CELL-RO remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether3 pvid=12 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether3 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether4 comment="CELL-RO remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether4 pvid=12 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether4 storm-rate=1 limit-broadcasts=yes
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# ===== IE-RO · step 5 · Services the Plant Owns =====
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# ===== IE-RO · step 6 · The Inner Firewall =====
/interface bridge vlan set [find comment=plant] vlan-ids=11-14,20,30,60
# ===== IE-RO · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.9.0.12 secret="********"
add service=login address=10.3.0.11 src-address=10.9.0.12 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== IE-RO · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 \
    src-address=10.9.0.12
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
# ===== IE-POST · step 2 · The Ring =====
/system identity set name=IE-POST
/interface ethernet
set sfp-sfpplus1 comment="IE-RO sfp-sfpplus2"
set sfp-sfpplus2 comment="IE-POWER sfp-sfpplus1"
/interface bridge add name=sw vlan-filtering=yes pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge port
# the dearest link of the ring, so this is the one RSTP keeps shut
add bridge=sw interface=sfp-sfpplus1 pvid=999 frame-types=admit-only-vlan-tagged \
    path-cost=50000
add bridge=sw interface=sfp-sfpplus2 pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge vlan
add bridge=sw vlan-ids=11-14,20,30 tagged=sfp-sfpplus1,sfp-sfpplus2 comment=plant
add bridge=sw vlan-ids=90 tagged=sw,sfp-sfpplus1,sfp-sfpplus2 comment=management
/interface vlan add name=vl90 interface=sw vlan-id=90 \
    comment="management only; this switch does not route"
/ip address add address=10.9.0.13/24 interface=vl90
/ip route add dst-address=0.0.0.0/0 gateway=10.9.0.1
/ip settings set ip-forward=no
/ipv6 settings set disable-ipv6=yes
# ===== IE-POST · step 3 · Ports: One Cell Each =====
/interface ethernet set ether1 comment="CELL-POST PLC" disabled=no
/interface bridge port add bridge=sw interface=ether1 pvid=13 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether1 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether2 comment="CELL-POST remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether2 pvid=13 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether2 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether3 comment="CELL-POST remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether3 pvid=13 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether3 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether4 comment="CELL-POST remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether4 pvid=13 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether4 storm-rate=1 limit-broadcasts=yes
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# ===== IE-POST · step 5 · Services the Plant Owns =====
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# ===== IE-POST · step 6 · The Inner Firewall =====
/interface bridge vlan set [find comment=plant] vlan-ids=11-14,20,30,60
# ===== IE-POST · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.9.0.13 secret="********"
add service=login address=10.3.0.11 src-address=10.9.0.13 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== IE-POST · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 \
    src-address=10.9.0.13
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
# ===== IE-POWER · step 2 · The Ring =====
/system identity set name=IE-POWER
/interface ethernet
set sfp-sfpplus1 comment="IE-POST sfp-sfpplus2"
set sfp-sfpplus2 comment="OT-CORE2 sfp-sfpplus1"
/interface bridge add name=sw vlan-filtering=yes pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge port
add bridge=sw interface=sfp-sfpplus1 pvid=999 frame-types=admit-only-vlan-tagged
add bridge=sw interface=sfp-sfpplus2 pvid=999 frame-types=admit-only-vlan-tagged
/interface bridge vlan
add bridge=sw vlan-ids=11-14,20,30 tagged=sfp-sfpplus1,sfp-sfpplus2 comment=plant
add bridge=sw vlan-ids=90 tagged=sw,sfp-sfpplus1,sfp-sfpplus2 comment=management
/interface vlan add name=vl90 interface=sw vlan-id=90 \
    comment="management only; this switch does not route"
/ip address add address=10.9.0.14/24 interface=vl90
/ip route add dst-address=0.0.0.0/0 gateway=10.9.0.1
/ip settings set ip-forward=no
/ipv6 settings set disable-ipv6=yes
# ===== IE-POWER · step 3 · Ports: One Cell Each =====
/interface ethernet set ether1 comment="CELL-POWER PLC" disabled=no
/interface bridge port add bridge=sw interface=ether1 pvid=14 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether1 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether2 comment="CELL-POWER remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether2 pvid=14 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether2 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether3 comment="CELL-POWER remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether3 pvid=14 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether3 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether4 comment="CELL-POWER remote I/O, drives, panel" disabled=no
/interface bridge port add bridge=sw interface=ether4 pvid=14 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether4 storm-rate=1 limit-broadcasts=yes
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# ===== IE-POWER · step 5 · Services the Plant Owns =====
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# ===== IE-POWER · step 6 · The Inner Firewall =====
/interface bridge vlan set [find comment=plant] vlan-ids=11-14,20,30,60
# ===== IE-POWER · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.9.0.14 secret="********"
add service=login address=10.3.0.11 src-address=10.9.0.14 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== IE-POWER · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 \
    src-address=10.9.0.14
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
# ===== FW-OT · step 6 · The Inner Firewall =====
/system identity set name=FW-OT
/ip settings set rp-filter=strict send-redirects=no accept-redirects=no \
    accept-source-route=no
/ipv6 settings set disable-ipv6=yes
/interface ethernet set ether1 comment="OT-CORE1 ether13"
/ip address add address=10.255.1.6/29 interface=ether1
/interface list add name=PLANT
/interface list member add list=PLANT interface=ether1
/interface ethernet set ether2 comment="DMZ-SW ether23"
/ip address add address=10.255.2.1/30 interface=ether2
/interface list add name=DMZ
/interface list member add list=DMZ interface=ether2
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# no route to the PLC cells: this box does not know they exist. No default route either
/ip route
add dst-address=10.3.0.0/24 gateway=10.255.1.1
add dst-address=10.35.0.0/16 gateway=10.255.2.2
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept in-interface-list=PLANT protocol=tcp dst-port=22 \
    src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
/ip firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=PLANT out-interface-list=DMZ \
    src-address=10.3.0.30 dst-address=10.35.1.10 protocol=tcp dst-port=1433
add chain=forward action=accept in-interface-list=PLANT out-interface-list=DMZ \
    src-address=10.3.0.0/24 dst-address=10.35.2.10 protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=PLANT out-interface-list=DMZ \
    src-address=10.3.0.50 dst-address=10.35.4.10 protocol=tcp dst-port=6514
add chain=forward action=drop log=yes log-prefix=FENCE comment="nothing else passes"
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# ===== FW-OT · step 9 · Reservoirs over LTE =====
/interface ethernet set ether3 disabled=no comment="TEL-HUB ether1"
/ip address add address=10.255.2.13/30 interface=ether3
/interface list add name=SITES
/interface list member add list=SITES interface=ether3
/ip firewall address-list
add list=scada address=10.2.0.10
add list=scada address=10.2.0.11
add list=dcs address=10.3.0.10
add list=dcs address=10.3.0.11
add list=site-routers address=10.6.1.1
add list=site-routers address=10.6.2.1
add list=site-routers address=10.6.3.1
add list=site-routers address=10.6.4.1
add list=site-routers address=10.6.5.1
add list=site-routers address=10.6.6.1
add list=site-routers address=10.6.7.1
add list=site-routers address=10.6.8.1
add list=site-routers address=10.6.9.1
add list=rtus address=10.6.1.2
add list=rtus address=10.6.2.2
add list=rtus address=10.6.3.2
add list=rtus address=10.6.4.2
add list=rtus address=10.6.5.2
add list=rtus address=10.6.6.2
add list=rtus address=10.6.7.2
add list=rtus address=10.6.8.2
add list=rtus address=10.6.9.2
add list=sites address=10.6.0.0/16
add list=sites address=10.255.2.14
/ip firewall filter
add chain=forward action=accept in-interface-list=PLANT out-interface-list=SITES \
    src-address-list=scada dst-address-list=rtus protocol=tcp dst-port=502 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=PLANT out-interface-list=SITES \
    src-address=10.3.0.20 dst-address-list=site-routers protocol=tcp dst-port=22 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=PLANT out-interface-list=SITES \
    src-address=10.3.0.20 dst-address=10.255.2.14 protocol=tcp dst-port=22 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address-list=sites dst-address-list=dcs protocol=udp dst-port=123 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address-list=site-routers dst-address-list=dcs protocol=udp dst-port=1812,1813 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address=10.255.2.14 dst-address-list=dcs protocol=udp dst-port=1812,1813 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address-list=site-routers dst-address=10.3.0.50 protocol=udp dst-port=514 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address=10.255.2.14 dst-address=10.3.0.50 protocol=udp dst-port=514 \
    place-before=[find comment="nothing else passes"]
/ip route
add dst-address=10.2.0.0/24 gateway=10.255.1.1
add dst-address=10.6.0.0/16 gateway=10.255.2.14
# ===== FW-OT · step 10 · Vendors, for Two Hours =====
# always allowed here; the cores decide when
/ip firewall filter
add chain=forward action=accept in-interface-list=DMZ out-interface-list=PLANT \
    src-address=10.35.3.10 dst-address=10.3.0.20 protocol=tcp dst-port=3389 \
    place-before=[find comment="nothing else passes"]
# ===== FW-OT · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.255.1.6 secret="********"
add service=login address=10.3.0.11 src-address=10.255.1.6 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== FW-OT · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 \
    src-address=10.255.1.6
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
# ===== DMZ-SW · step 7 · The DMZ =====
/system identity set name=DMZ-SW
/ip settings set rp-filter=strict send-redirects=no accept-redirects=no \
    accept-source-route=no
/ipv6 settings set disable-ipv6=yes
/interface ethernet set ether1 comment="DMZ-HISTORIAN"
/ip address add address=10.35.1.1/24 interface=ether1
/interface ethernet set ether2 comment="DMZ-PATCH"
/ip address add address=10.35.2.1/24 interface=ether2
/interface ethernet set ether3 comment="DMZ-JUMP"
/ip address add address=10.35.3.1/24 interface=ether3
/interface ethernet set ether4 comment="DMZ-LOGS"
/ip address add address=10.35.4.1/24 interface=ether4
/interface ethernet set ether23 comment="FW-OT ether2"
/ip address add address=10.255.2.2/30 interface=ether23
/interface list add name=PLANT
/interface list member add list=PLANT interface=ether23
/interface ethernet set ether24 comment="EDGE ether3"
/ip address add address=10.255.2.5/30 interface=ether24
/interface list add name=EDGE
/interface list member add list=EDGE interface=ether24
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
# only the site-operations network talks to the DMZ, so only that prefix has a way back
/ip route
add dst-address=10.3.0.0/24 gateway=10.255.2.1
add dst-address=0.0.0.0/0 gateway=10.255.2.6
/ip firewall address-list add list=private address=10.0.0.0/8
/ip firewall address-list add list=private address=172.16.0.0/12
/ip firewall address-list add list=private address=192.168.0.0/16
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept in-interface-list=EDGE protocol=tcp dst-port=22 \
    src-address=10.4.1.0/24
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
/ip firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=PLANT src-address=10.3.0.30 \
    dst-address=10.35.1.10 protocol=tcp dst-port=1433
add chain=forward action=accept in-interface-list=PLANT src-address=10.3.0.0/24 \
    dst-address=10.35.2.10 protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=PLANT src-address=10.3.0.50 \
    dst-address=10.35.4.10 protocol=tcp dst-port=6514
add chain=forward action=accept in-interface-list=EDGE src-address=10.4.1.20 \
    dst-address=10.35.1.10 protocol=tcp dst-port=1433
add chain=forward action=accept in-interface-list=EDGE src-address=10.4.0.0/23 \
    dst-address=10.35.1.10 protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=EDGE src-address=10.5.0.0/24 \
    dst-address=10.35.3.10 protocol=tcp dst-port=443
add chain=forward action=accept src-address=10.35.2.10 dst-address-list=!private \
    out-interface-list=EDGE protocol=tcp dst-port=443
add chain=forward action=accept src-address=10.35.2.10 dst-address=9.9.9.9 protocol=udp \
    dst-port=53 out-interface-list=EDGE
add chain=forward action=accept src-address=10.35.0.0/16 dst-address=10.255.2.6 \
    protocol=udp dst-port=123
add chain=forward action=drop log=yes log-prefix=FENCE comment="nothing else passes"
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.255.2.6
# ===== DMZ-SW · step 10 · Vendors, for Two Hours =====
/ip firewall filter
add chain=forward action=accept out-interface-list=PLANT src-address=10.35.3.10 \
    dst-address=10.3.0.20 protocol=tcp dst-port=3389 \
    place-before=[find comment="nothing else passes"]
# ===== DMZ-SW · step 11 · Protecting the Boxes =====
# office staff run this one, plant staff run the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.4.1.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
# no RADIUS here: the DMZ may not open a connection to the office, not even for this
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== DMZ-SW · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.35.4.10 \
    src-address=10.35.4.1
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
/ip firewall filter
add chain=forward action=accept in-interface-list=EDGE src-address=10.255.2.6 \
    dst-address=10.35.4.10 protocol=udp dst-port=514 \
    place-before=[find comment="nothing else passes"]
add chain=forward action=accept in-interface-list=EDGE src-address=10.255.2.10 \
    dst-address=10.35.4.10 protocol=udp dst-port=514 \
    place-before=[find comment="nothing else passes"]
# ===== EDGE · step 8 · The Office and the Outer Firewall =====
/system identity set name=EDGE
/ip settings set rp-filter=strict send-redirects=no accept-redirects=no \
    accept-source-route=no
/ipv6 settings set disable-ipv6=yes
/interface ethernet set ether1 comment="internet provider"
/ip address add address=198.51.100.2/30 interface=ether1
/interface list add name=INET
/interface list member add list=INET interface=ether1
/interface ethernet set ether2 comment="OFF-SW ether24"
/ip address add address=10.255.2.9/30 interface=ether2
/interface list add name=OFFICE
/interface list member add list=OFFICE interface=ether2
/interface ethernet set ether3 comment="DMZ-SW ether24"
/ip address add address=10.255.2.6/30 interface=ether3
/interface list add name=DMZ
/interface list member add list=DMZ interface=ether3
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
/ip route
add dst-address=0.0.0.0/0 gateway=198.51.100.1
add dst-address=10.4.0.0/23 gateway=10.255.2.10
add dst-address=10.35.0.0/16 gateway=10.255.2.5
# every other private address, the plant included, ends here
add dst-address=10.0.0.0/8 blackhole
add dst-address=172.16.0.0/12 blackhole
add dst-address=192.168.0.0/16 blackhole
/ip firewall nat add chain=srcnat out-interface-list=INET action=masquerade
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept in-interface-list=OFFICE src-address=10.4.1.0/24 \
    protocol=tcp dst-port=22
add chain=input action=accept in-interface-list=OFFICE src-address=10.4.1.0/24 \
    protocol=udp dst-port=123
add chain=input action=accept in-interface-list=OFFICE src-address=10.255.2.10 \
    protocol=udp dst-port=123
add chain=input action=accept in-interface-list=DMZ src-address=10.35.0.0/16 protocol=udp \
    dst-port=123
add chain=input action=accept in-interface-list=DMZ src-address=10.255.2.5 protocol=udp \
    dst-port=123
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
# the office reads a copy; it never sees where the copy came from
/ip firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=OFFICE out-interface-list=DMZ \
    src-address=10.4.1.20 dst-address=10.35.1.10 protocol=tcp dst-port=1433
add chain=forward action=accept in-interface-list=OFFICE out-interface-list=DMZ \
    src-address=10.4.0.0/23 dst-address=10.35.1.10 protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=OFFICE out-interface-list=DMZ \
    src-address=10.4.1.0/24 dst-address=10.255.2.5 protocol=tcp dst-port=22
add chain=forward action=accept in-interface-list=OFFICE out-interface-list=INET \
    src-address=10.4.0.0/23 protocol=tcp dst-port=80,443,587,993
add chain=forward action=accept in-interface-list=OFFICE out-interface-list=INET \
    src-address=10.4.1.10 protocol=udp dst-port=53
add chain=forward action=accept in-interface-list=OFFICE out-interface-list=INET \
    src-address=10.4.1.10 protocol=tcp dst-port=53
add chain=forward action=accept in-interface-list=DMZ out-interface-list=INET \
    src-address=10.35.2.10 protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=DMZ out-interface-list=INET \
    src-address=10.35.2.10 dst-address=9.9.9.9 protocol=udp dst-port=53
add chain=forward action=drop log=yes log-prefix=FENCE comment="nothing else passes"
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=162.159.200.1,162.159.200.123
/system ntp server set enabled=yes
# ===== EDGE · step 10 · Vendors, for Two Hours =====
/interface wireguard add name=vendors listen-port=51820 mtu=1420
/interface list add name=VENDOR
/interface list member add list=VENDOR interface=vendors
/ip address add address=10.5.0.1/24 interface=vendors
/ip firewall filter
add chain=input action=accept in-interface-list=INET protocol=udp dst-port=51820 \
    place-before=[find comment="nothing else talks to this box"]
/ip firewall filter
add chain=forward action=accept in-interface-list=VENDOR out-interface-list=DMZ \
    src-address=10.5.0.0/24 dst-address=10.35.3.10 protocol=tcp dst-port=443 \
    place-before=[find comment="nothing else passes"]
# --- wait a few seconds, then: ---
# one peer per person, off until that person has a job here. The second factor is on the
# jump host
/interface wireguard peers add interface=vendors name=pump-maker-1 \
    public-key="<key of the vendor's engineer>" allowed-address=10.5.0.9/32 disabled=yes
# ===== EDGE · step 11 · Protecting the Boxes =====
# office staff run this one, plant staff run the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.4.1.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.4.1.10 src-address=10.255.2.9 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== EDGE · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.35.4.10 \
    src-address=10.255.2.6
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
/ip firewall filter
add chain=forward action=accept in-interface-list=OFFICE out-interface-list=DMZ \
    src-address=10.255.2.10 dst-address=10.35.4.10 protocol=udp dst-port=514 \
    place-before=[find comment="nothing else passes"]
# ===== OFF-SW · step 8 · The Office and the Outer Firewall =====
/system identity set name=OFF-SW
/interface bridge add name=sw vlan-filtering=yes pvid=999 \
    frame-types=admit-only-vlan-tagged dhcp-snooping=yes
/interface bridge vlan add bridge=sw vlan-ids=40,41 tagged=sw
/ip settings set rp-filter=strict send-redirects=no accept-redirects=no \
    accept-source-route=no
/ipv6 settings set disable-ipv6=yes
/interface vlan add name=vl40 interface=sw vlan-id=40 comment=OFFICE
/ip address add address=10.4.0.1/24 interface=vl40
/interface vlan add name=vl41 interface=sw vlan-id=41 comment=OFFICE-SRV
/ip address add address=10.4.1.1/24 interface=vl41
# a desk that starts answering DHCP is ignored; the servers may answer
/interface ethernet set ether1 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether1 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether1 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether2 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether2 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether2 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether3 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether3 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether3 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether4 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether4 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether4 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether5 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether5 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether5 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether6 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether6 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether6 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether7 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether7 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether7 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether8 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether8 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether8 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether9 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether9 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether9 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether10 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether10 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether10 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether11 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether11 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether11 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether12 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether12 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether12 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether13 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether13 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether13 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether14 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether14 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether14 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether15 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether15 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether15 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether16 comment="desk" disabled=no
/interface bridge port add bridge=sw interface=ether16 pvid=40 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether16 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether17 comment="office server" disabled=no
/interface bridge port add bridge=sw interface=ether17 pvid=41 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether17 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether18 comment="office server" disabled=no
/interface bridge port add bridge=sw interface=ether18 pvid=41 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether18 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether19 comment="office server" disabled=no
/interface bridge port add bridge=sw interface=ether19 pvid=41 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether19 storm-rate=1 limit-broadcasts=yes
/interface ethernet set ether20 comment="office server" disabled=no
/interface bridge port add bridge=sw interface=ether20 pvid=41 \
    frame-types=admit-only-untagged-and-priority-tagged edge=yes bpdu-guard=yes
/interface ethernet switch port set ether20 storm-rate=1 limit-broadcasts=yes
/interface bridge port set [find pvid=41] trusted=yes
/interface ethernet set ether24 comment="EDGE ether2"
/ip address add address=10.255.2.10/30 interface=ether24
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
/ip dhcp-relay add name=desks interface=vl40 dhcp-server=10.4.1.10 local-address=10.4.0.1 \
    disabled=no
/ip route add dst-address=0.0.0.0/0 gateway=10.255.2.9
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.255.2.9
# ===== OFF-SW · step 11 · Protecting the Boxes =====
# office staff run this one, plant staff run the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.4.1.0/24
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept src-address=10.4.1.0/24 protocol=tcp dst-port=22
add chain=input action=accept in-interface=vl40 protocol=udp dst-port=67
add chain=input action=accept src-address=10.4.1.10 protocol=udp dst-port=67
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.4.1.10 src-address=10.255.2.10 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== OFF-SW · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.35.4.10 \
    src-address=10.255.2.10
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
# ===== TEL-HUB · step 9 · Reservoirs over LTE =====
/system identity set name=TEL-HUB
/ip settings set rp-filter=strict send-redirects=no accept-redirects=no \
    accept-source-route=no
/ipv6 settings set disable-ipv6=yes
/interface ethernet set ether1 comment="FW-OT ether3"
/ip address add address=10.255.2.14/30 interface=ether1
/interface list add name=PLANT
/interface list member add list=PLANT interface=ether1
/interface ethernet set ether2 comment="private APN of the mobile operator"
/ip address add address=100.64.0.10/29 interface=ether2
/interface list add name=APN
/interface list member add list=APN interface=ether2
# a port without a label is a port nobody asked for
/interface ethernet set [find where !comment] disabled=yes
/interface wireguard add name=sites mtu=1400 listen-port=51820 comment="one key per site"
/interface list add name=SITES
/interface list member add list=SITES interface=sites
/ip address add address=10.255.3.2/27 interface=sites
/ip route
add dst-address=100.64.6.0/24 gateway=100.64.0.9 \
    comment="the SIM cards. There is no default route"
add dst-address=10.2.0.0/24 gateway=10.255.2.13
add dst-address=10.3.0.0/24 gateway=10.255.2.13
add dst-address=10.6.0.0/16 gateway=sites
/ip firewall address-list
add list=scada address=10.2.0.10
add list=scada address=10.2.0.11
add list=dcs address=10.3.0.10
add list=dcs address=10.3.0.11
add list=site-routers address=10.6.1.1
add list=site-routers address=10.6.2.1
add list=site-routers address=10.6.3.1
add list=site-routers address=10.6.4.1
add list=site-routers address=10.6.5.1
add list=site-routers address=10.6.6.1
add list=site-routers address=10.6.7.1
add list=site-routers address=10.6.8.1
add list=site-routers address=10.6.9.1
add list=rtus address=10.6.1.2
add list=rtus address=10.6.2.2
add list=rtus address=10.6.3.2
add list=rtus address=10.6.4.2
add list=rtus address=10.6.5.2
add list=rtus address=10.6.6.2
add list=rtus address=10.6.7.2
add list=rtus address=10.6.8.2
add list=rtus address=10.6.9.2
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept in-interface-list=APN src-address=100.64.6.0/24 protocol=udp \
    dst-port=51820
add chain=input action=accept in-interface-list=PLANT protocol=tcp dst-port=22 \
    src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
/ip firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=PLANT out-interface-list=SITES \
    src-address-list=scada dst-address-list=rtus protocol=tcp dst-port=502
add chain=forward action=accept in-interface-list=PLANT out-interface-list=SITES \
    src-address=10.3.0.20 dst-address-list=site-routers protocol=tcp dst-port=22
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address=10.6.0.0/16 dst-address-list=dcs protocol=udp dst-port=123
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address-list=site-routers dst-address-list=dcs protocol=udp dst-port=1812,1813
add chain=forward action=accept in-interface-list=SITES out-interface-list=PLANT \
    src-address-list=site-routers dst-address=10.3.0.50 protocol=udp dst-port=514
add chain=forward action=drop log=yes log-prefix=FENCE comment="nothing else passes"
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# --- wait a few seconds, then: ---
# allowed-address is also the source check: router 1 cannot send as reservoir 2.
# The SIM addresses are fixed, so the hub can call as well: WireGuard ignores a site
# whose clock went backwards
/interface wireguard peers
add interface=sites name=r01 public-key="<key of site 1>" endpoint-address=100.64.6.1 \
    endpoint-port=51820 allowed-address=10.6.1.0/29,10.255.3.3/32
add interface=sites name=r02 public-key="<key of site 2>" endpoint-address=100.64.6.2 \
    endpoint-port=51820 allowed-address=10.6.2.0/29,10.255.3.4/32
add interface=sites name=r03 public-key="<key of site 3>" endpoint-address=100.64.6.3 \
    endpoint-port=51820 allowed-address=10.6.3.0/29,10.255.3.5/32
add interface=sites name=r04 public-key="<key of site 4>" endpoint-address=100.64.6.4 \
    endpoint-port=51820 allowed-address=10.6.4.0/29,10.255.3.6/32
add interface=sites name=r05 public-key="<key of site 5>" endpoint-address=100.64.6.5 \
    endpoint-port=51820 allowed-address=10.6.5.0/29,10.255.3.7/32
add interface=sites name=r06 public-key="<key of site 6>" endpoint-address=100.64.6.6 \
    endpoint-port=51820 allowed-address=10.6.6.0/29,10.255.3.8/32
add interface=sites name=r07 public-key="<key of site 7>" endpoint-address=100.64.6.7 \
    endpoint-port=51820 allowed-address=10.6.7.0/29,10.255.3.9/32
add interface=sites name=r08 public-key="<key of site 8>" endpoint-address=100.64.6.8 \
    endpoint-port=51820 allowed-address=10.6.8.0/29,10.255.3.10/32
add interface=sites name=r09 public-key="<key of site 9>" endpoint-address=100.64.6.9 \
    endpoint-port=51820 allowed-address=10.6.9.0/29,10.255.3.11/32
# ===== TEL-HUB · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.255.2.14 secret="********"
add service=login address=10.3.0.11 src-address=10.255.2.14 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== TEL-HUB · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 \
    src-address=10.255.2.14
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
# ===== RTU-R01 · step 9 · Reservoirs over LTE =====
/system identity set name=RTU-R01
# site 1; for site n change r01, 10.6.1, 10.255.3.3 and the SIM
/ip settings set rp-filter=strict send-redirects=no accept-redirects=no \
    accept-source-route=no
/ipv6 settings set disable-ipv6=yes
/interface ethernet set ether1 comment="RTU"
/ip address add address=10.6.1.1/29 interface=ether1
/interface lte apn add name=plant apn=plant.operator.example add-default-route=no \
    use-peer-dns=no
/interface lte set lte1 apn-profiles=plant
# time from GPS, so that a log line has the right date before the tunnel is up
# (needs the extra package gps and an antenna outside the box)
/system gps set port=gps channel=0 enabled=yes set-system-time=yes \
    gps-antenna-select=external
/interface wireguard add name=hub mtu=1400 listen-port=51820
/ip address add address=10.255.3.3/27 interface=hub
/ip route
add dst-address=100.64.0.10/32 gateway=lte1 \
    comment="the hub and nothing else on the operator's side"
# without pref-src this box asks for the time from its tunnel address, and the fences
# refuse it
add dst-address=10.2.0.0/24 gateway=hub pref-src=10.6.1.1
add dst-address=10.3.0.0/24 gateway=hub pref-src=10.6.1.1
/ip firewall address-list
add list=scada address=10.2.0.10
add list=scada address=10.2.0.11
add list=dcs address=10.3.0.10
add list=dcs address=10.3.0.11
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept in-interface=lte1 protocol=udp dst-port=51820 \
    src-address=100.64.0.10
add chain=input action=accept in-interface=hub protocol=tcp dst-port=22 \
    src-address=10.3.0.20
add chain=input action=drop log=yes log-prefix=DOOR comment="nothing else talks to this box"
/ip firewall filter
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=hub out-interface=ether1 \
    src-address-list=scada dst-address=10.6.1.2 protocol=tcp dst-port=502
add chain=forward action=accept in-interface=ether1 out-interface=hub src-address=10.6.1.2 \
    dst-address-list=dcs protocol=udp dst-port=123
add chain=forward action=drop log=yes log-prefix=FENCE comment="nothing else passes"
/system clock set time-zone-autodetect=no time-zone-name=UTC
/system ntp client set enabled=yes servers=10.3.0.10,10.3.0.11
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=hub name=tel-hub public-key="<key of the hub>" \
    endpoint-address=100.64.0.10 endpoint-port=51820 \
    allowed-address=10.2.0.0/24,10.3.0.0/24,10.255.3.2/32 persistent-keepalive=25s
# ===== RTU-R01 · step 11 · Protecting the Boxes =====
# one machine administers the plant
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip service set ssh address=10.3.0.20
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ip dns set allow-remote-requests=no
# RouterOS asks its own user list first, so keep one sealed account there and nobody else
/radius
add service=login address=10.3.0.10 src-address=10.6.1.1 secret="********"
add service=login address=10.3.0.11 src-address=10.6.1.1 secret="********"
/user aaa set use-radius=yes default-group=read
/user settings set minimum-password-length=16 minimum-categories=3
/user add name=breakglass group=full password="********"
/user disable admin
# ===== RTU-R01 · step 12 · Evidence =====
/system logging action add name=evidence target=remote remote=10.3.0.50 src-address=10.6.1.1
/system logging
add topics=critical action=evidence
add topics=error action=evidence
add topics=warning action=evidence
add topics=info action=evidence
