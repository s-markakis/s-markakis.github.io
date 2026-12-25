# Build: The Law Firm Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-law-firm.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== ACC-1 — C9200L-48P · VLANs and every endpoint port =====
# ACC-1 — CRS354-48P-4S+2Q+ (RouterOS 7)
# enforcement OFF now, ON at the end (lock-out safety)
/system identity set name=ACC-1
/interface bonding add name=bond1 slaves=sfp-sfpplus1,sfp-sfpplus2 mode=802.3ad comment="to CORE"
/interface bridge add name=bridge vlan-filtering=no
/interface bridge port add bridge=bridge interface=bond1 frame-types=admit-only-vlan-tagged
:for i from=1 to=16 do={
  /interface bridge port add bridge=bridge interface=("ether" . $i) pvid=20 \
frame-types=admit-only-untagged-and-priority-tagged comment="desk (PC behind \
          phone)"
}
/interface bridge port add bridge=bridge interface=ether17 pvid=20 comment="reception \
    PC"
/interface bridge port add bridge=bridge interface=ether25 pvid=45 \
    comment="MFP-1"
:for i from=41 to=44 do={ /interface bridge port add bridge=bridge \
    interface=("ether" . $i) pvid=50 comment="meeting room" }
:for i from=33 to=40 do={ /interface bridge port add bridge=bridge \
    interface=("ether" . $i) pvid=60 learn=no comment="security" \
    }
# one per camera
/interface bridge host add bridge=bridge interface=ether33 mac-address=AC:CC:8E:00:00:21
{
  :local t "bond1"
  :for i from=1 to=16 do={ :set t ($t . ",ether" . $i) }
# voice VLAN on the desk ports
/interface bridge vlan add bridge=bridge vlan-ids=40 tagged=$t
}
# one row per VLAN; ether21-22 are the APs of step 2 (they get 99 untagged)
/interface bridge vlan add bridge=bridge vlan-ids=10,20,50 tagged=bond1,ether21,ether22
/interface bridge vlan add bridge=bridge vlan-ids=45,60 tagged=bond1
/interface bridge vlan add bridge=bridge vlan-ids=99 tagged=bridge,bond1
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.20.99.11/24 interface=v99-mgmt
/ip route add gateway=10.20.99.1
# phones learn VLAN 40
/ip neighbor discovery-settings set lldp-med-net-policy-vlan=40
# now safe to enforce VLANs
/interface bridge set bridge vlan-filtering=yes
# no "port-security maximum 2": meeting ports rely on the guest VLAN having nowhere to go
# ===== AP switch ports (both floors) =====
# ACC-1/ACC-2 ether21-22 — AP trunks (mgmt untagged, lawyer/staff/guest tagged)
/interface bridge port
add bridge=bridge interface=ether21 pvid=99 comment="AP (local switching)"
add bridge=bridge interface=ether22 pvid=99 comment="AP (local switching)"
# their VLANs are already in step 1's table
# ===== CORE — C9200-24T · VLANs, LACP to the floors, SVIs =====
# CORE — CRS326-24S+2Q+ as a Layer 2 core.
# The SVIs move to R1 (a CCR2004): MikroTik switches route in hardware, but not with a firewall
# on every inter-VLAN packet, which this design needs. See the appendix.
/interface bonding
add name=bond-acc1 slaves=sfp-sfpplus1,sfp-sfpplus2 mode=802.3ad \
    transmit-hash-policy=layer-2-and-3
add name=bond-acc2 slaves=sfp-sfpplus3,sfp-sfpplus4 mode=802.3ad \
    transmit-hash-policy=layer-2-and-3
# STP root
/interface bridge add name=bridge vlan-filtering=no priority=0x1000
/interface bridge port
add bridge=bridge interface=bond-acc1 frame-types=admit-only-vlan-tagged
add bridge=bridge interface=bond-acc2 frame-types=admit-only-vlan-tagged
add bridge=bridge interface=sfp-sfpplus24 frame-types=admit-only-vlan-tagged \
    comment="R1 (CCR2004)"
/interface bridge vlan
add bridge=bridge vlan-ids=10,20,30,40,45,50,60 \
    tagged=bond-acc1,bond-acc2,sfp-sfpplus24
add bridge=bridge vlan-ids=99 tagged=bridge,bond-acc1,bond-acc2,sfp-sfpplus24
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.20.99.2/24 interface=v99-mgmt
/ip route add gateway=10.20.99.1
/interface bridge set bridge vlan-filtering=yes

# on R1 (CCR2004), port sfp-sfpplus1: one VLAN interface per routed VLAN replaces each Cisco SVI
#   /interface vlan add name=v10-lawyers interface=sfp-sfpplus1 vlan-id=10
#   /ip address add address=10.20.10.1/24 interface=v10-lawyers
#   … v20-staff, v30-srv, v40-voice, v45-print, v60-security, v99-mgmt the same way
# ===== ACC-1 / ACC-2 — the matching uplink =====
# ACC-1/ACC-2 — bond1 (sfp-sfpplus1 + sfp-sfpplus2, LACP, tagged frames only) was built with the
# VLAN table in step 1; this step only plugs in the core. Both members must show as active:
/interface bonding monitor bond1 once
# ===== CORE — server ports and DHCP relay =====
# CORE — server ports on VLAN 30 (the pvid is enough: step 3 already carries VLAN 30 to R1)
/interface bridge port
add bridge=bridge interface=sfp-sfpplus5 pvid=30 comment="SERVERS: DC01 DMS01 FS01 NAS01 \
    (sfp5-8)"
# on R1: relay each client VLAN's DHCP to DC01 (= Cisco ip helper-address)
/ip dhcp-relay
add name=r-lawyers interface=v10-lawyers dhcp-server=10.20.30.10 local-address=10.20.10.1
add name=r-staff interface=v20-staff dhcp-server=10.20.30.10 local-address=10.20.20.1
add name=r-voice interface=v40-voice dhcp-server=10.20.30.10 local-address=10.20.40.1
add name=r-print interface=v45-print dhcp-server=10.20.30.10 local-address=10.20.45.1
# ===== ACC-1 / ACC-2 — DHCP snooping, then DAI =====
# ACC-1/ACC-2 — DHCP snooping on the bridge. RouterOS has no ARP inspection (DAI):
# the bridge snoops DHCP only and never checks ARP against the leases, so the
# Cisco DAI step has no RouterOS line (see the mapping table at the end).
/interface bridge set bridge dhcp-snooping=yes
# only the uplink to CORE is trusted (the relay/real DHCP server is upstream)
/interface bridge port set [find interface=bond1] trusted=yes
# the AP ports carry many clients; keep them trusted so bursts don't trip the bridge
/interface bridge port set [find interface=ether21] trusted=yes
/interface bridge port set [find interface=ether22] trusted=yes
# ===== CORE — user-VLAN ACLs =====
# R1 (CCR2004) — the same policy as a STATEFUL forward chain
/ip firewall address-list
add list=DC address=10.20.30.10
add list=DMS address=10.20.30.20
add list=FS address=10.20.30.21
/interface list add name=USERS
/interface list add name=WAN comment="the two lines join in steps 9 and 10"
/interface list member
add list=USERS interface=v10-lawyers
add list=USERS interface=v20-staff
add list=USERS interface=v40-voice
# input = TO the router; forward = THROUGH it; first match wins; end drop = default-deny
/ip firewall filter
add chain=forward action=accept connection-state=established,related,untracked
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface=v10-lawyers dst-address-list=DC
add chain=forward action=accept in-interface=v10-lawyers dst-address-list=DMS protocol=tcp \
    dst-port=443
add chain=forward action=accept in-interface=v10-lawyers dst-address-list=FS protocol=tcp \
    dst-port=445
add chain=forward action=accept in-interface=v10-lawyers out-interface=v45-print \
    protocol=tcp dst-port=9100
add chain=forward action=accept in-interface=v20-staff dst-address-list=DC
add chain=forward action=accept in-interface=v20-staff dst-address-list=DMS protocol=tcp \
    dst-port=443
add chain=forward action=accept in-interface=v20-staff out-interface=v45-print \
    protocol=tcp dst-port=9100
add chain=forward action=accept src-address=10.20.20.50 dst-address=10.20.60.10 \
    protocol=tcp dst-port=443
add chain=forward action=accept in-interface-list=USERS out-interface-list=WAN
# the final drop comes last, two blocks below
# no "established" flags, no per-UDP-reply lines: connection tracking handles every reply
# ===== CORE — server, security and management ACLs =====
# R1, the same chain continued: RouterOS has no per-SVI inbound ACL, so each VLAN is matched
# by in-interface=<the VLAN>
/ip firewall filter
# V30 SERVERS: established replies, then the short list DC01 may start
add chain=forward in-interface=v30-srv connection-state=established,related action=accept
add chain=forward in-interface=v30-srv src-address=10.20.30.10 dst-address=10.20.0.0/16 \
    protocol=udp dst-port=53,88,389,123,67 action=accept
add chain=forward in-interface=v30-srv src-address=10.20.30.10 dst-address=10.20.99.0/24 \
    protocol=udp dst-port=1812,1813 action=accept comment="RADIUS replies"
add chain=forward in-interface=v30-srv dst-address=10.0.0.0/8 action=drop log=yes \
    comment="no server -> other internal"
add chain=forward in-interface=v30-srv src-address=10.20.30.10 protocol=udp \
    dst-port=53,123 action=accept comment="DC forwarders + NTP out"
add chain=forward in-interface=v30-srv protocol=tcp dst-port=443 action=accept \
    comment="updates + offsite backup"
add chain=forward in-interface=v30-srv action=drop log=yes
# V60 SECURITY: answers reception, NTP only, no internet ever
add chain=forward in-interface=v60-security src-address=10.20.60.10 \
    dst-address=10.20.20.50 connection-state=established action=accept
add chain=forward in-interface=v60-security dst-address=10.20.30.10 protocol=udp \
    dst-port=123 action=accept
add chain=forward in-interface=v60-security action=drop log=yes comment="SECURITY: no \
    internet, ever"
# V99 MGMT: the whole LAN, plus 443 out for firmware
add chain=forward in-interface=v99-mgmt dst-address=10.20.0.0/16 action=accept
add chain=forward in-interface=v99-mgmt protocol=tcp dst-port=443 action=accept
add chain=forward in-interface=v99-mgmt action=drop log=yes
# ===== CORE — apply the ACLs (one per SVI, inbound) =====
# On RouterOS there is no "ip access-group in" to apply per SVI: the rules written
# in the ACL step already match on in-interface=<the VLAN>, so they take effect the
# moment they exist. The only job here is ordering — keep every per-VLAN block above
# the final "chain=forward action=drop" so the default-deny stays last.
/ip firewall filter
# phones and printers: time and names from the DC, plus what each one is for
add chain=forward action=accept in-interface=v40-voice dst-address-list=DC protocol=udp \
    dst-port=53,123
add chain=forward action=accept in-interface=v45-print dst-address-list=DC protocol=udp \
    dst-port=53,123
add chain=forward action=accept in-interface=v45-print dst-address-list=DC protocol=tcp \
    dst-port=636 comment="LDAPS address book"
add chain=forward action=accept in-interface=v45-print dst-address-list=FS protocol=tcp \
    dst-port=445 comment="scan-to-folder"
add chain=forward action=accept in-interface=v45-print out-interface-list=WAN protocol=tcp \
    dst-port=587 comment="scan-to-email"
add chain=forward action=drop log=yes log-prefix=FWD-DROP
# ===== ACC-1 / ACC-2 — AAA, RADIUS, desk-port template =====
# ACC-1 / ACC-2 — RouterOS dot1x server (CRS3xx) with NPS as RADIUS
/radius add service=dot1x address=10.20.30.10 \
    secret="<radius-shared-secret>" src-address=10.20.99.11
/interface dot1x server
add interface=ether1 auth-types=dot1x,mac-auth reject-vlan-id=666 server-fail-vlan-id=20 \
    comment="desk 1: machine certificate, or MAC for printers"
# … one entry per desk port. NPS returns the VLAN (Tunnel-Pvt-Group-ID) exactly as for Cisco.
# Check the property names on your release; they've changed between RouterOS 7 versions.
# dead end until authenticated
/interface bridge port set [find interface=ether1] pvid=666
# ===== R1-EDGE — LAN side and guest DHCP =====
# R1-EDGE — CCR2004: the guest VLAN arrives on the same trunk as the rest (sfp-sfpplus1)
/interface vlan add name=v50-guest interface=sfp-sfpplus1 vlan-id=50
/ip address add address=10.20.50.1/24 interface=v50-guest
/ip pool add name=p-guest ranges=10.20.50.10-10.20.50.250
/ip dhcp-server add name=d-guest interface=v50-guest address-pool=p-guest lease-time=4h
# guests get public resolvers, never DC01
/ip dhcp-server network add address=10.20.50.0/24 gateway=10.20.50.1 \
    dns-server=9.9.9.9,1.1.1.1
/queue simple add name=guest target=10.20.50.0/24 max-limit=50M/50M
# ===== CORE — uplink to R1, transit SVI, the guest backstop ACL =====
# CORE has nothing to add: it is Layer 2, and VLAN 50 already reaches R1 on the trunk from step 3.
# With every VLAN routed on R1 there is no transit network and no second path to block.
# The guest backstop is R1's GUEST-DROP rule, in step 8.
/interface bridge vlan print where bridge=bridge
# ===== R1-EDGE — zone-based firewall =====
# R1 (CCR2004) — zones become interface lists, zone pairs become forward rules
/interface list add name=GUEST
/interface list member add list=GUEST interface=v50-guest
# step 5's chain already decides for every inside VLAN. Only the guests are new,
# and they go above its final drop
/ip firewall filter
add chain=forward action=accept in-interface-list=GUEST out-interface-list=WAN \
    place-before=[find log-prefix=FWD-DROP] comment="guest -> internet"
add chain=forward action=drop in-interface-list=GUEST log=yes log-prefix=GUEST-DROP \
    place-before=[find log-prefix=FWD-DROP] comment="no GUEST→INSIDE pair = this line"
# ===== R1-EDGE — put the inside interfaces in their zones =====
# R1-EDGE — RouterOS groups interfaces with lists, not ZBF zones
/interface list add name=INSIDE
/interface list member
add list=INSIDE interface=v10-lawyers
add list=INSIDE interface=v20-staff
# … v30-srv, v40-voice, v45-print, v60-security and v99-mgmt too; v50-guest never
# ===== R1-EDGE — fibre WAN and PAT (route-map form, ready for the second WAN) =====
# R1 (CCR2004) — fibre and NAT
/interface list member add list=WAN interface=ether1
/ip address add address=203.0.113.10/29 interface=ether1 comment="fibre"
/ip firewall nat add chain=srcnat action=masquerade out-interface-list=WAN
# masquerade follows whichever WAN a packet leaves on: no per-interface NAT rules needed
# SIP ALG off for the hosted PBX
/ip firewall service-port set sip disabled=yes
# ===== R1-EDGE — the 5G port and its NAT rule =====
# R1-EDGE — the 5G backup WAN; its default route waits at distance 2
/interface list member add list=WAN interface=ether2
/ip dhcp-client add interface=ether2 default-route-distance=2 use-peer-dns=no \
    comment="5G (bridge mode)"
# no NAT rule to add: step 9's masquerade covers every interface in the WAN list
# ===== R1-EDGE — IP SLA, tracked default, NAT cleanup =====
# R1 (CCR2004) — recursive failover replaces IP SLA + track
/ip route
add dst-address=1.1.1.1/32 gateway=203.0.113.9 scope=10 comment="probe via \
    fibre"
add dst-address=0.0.0.0/0 gateway=1.1.1.1 target-scope=11 check-gateway=ping distance=1 \
    comment="main: fibre"
# fibre down = this route goes, and the 5G default at distance 2 takes over
# netwatch replaces the EEM applet: flush NAT state when the fibre path changes
/tool netwatch add host=1.1.1.1 interval=10s \
down-script="/ip firewall connection remove [find]" up-script="/ip firewall \
        connection remove [find]"
# ===== R1-EDGE — the firm-specific parts of the FlexVPN =====
# R1 (CCR2004) — RouterOS also does IKEv2 with EAP via RADIUS, but most MikroTik
# remote-access builds use WireGuard: simpler, faster, one key per laptop.
/interface wireguard add name=wg-lawyers listen-port=13231
/interface wireguard peers add interface=wg-lawyers public-key="<partner laptop 1 \
    key>" \
    allowed-address=10.20.200.16/32 comment="partner laptop 1"
/ip address add address=10.20.200.1/24 interface=wg-lawyers
/ip firewall filter add chain=input action=accept in-interface-list=WAN protocol=udp \
    dst-port=13231 comment="WireGuard"
# what a remote lawyer may reach: the DC, the DMS, the file server, then the internet
/ip firewall filter
add chain=forward action=accept in-interface=wg-lawyers dst-address-list=DC \
    place-before=[find log-prefix=FWD-DROP]
add chain=forward action=accept in-interface=wg-lawyers dst-address-list=DMS protocol=tcp \
    dst-port=443 place-before=[find log-prefix=FWD-DROP]
add chain=forward action=accept in-interface=wg-lawyers dst-address-list=FS protocol=tcp \
    dst-port=445 place-before=[find log-prefix=FWD-DROP]
add chain=forward action=accept in-interface=wg-lawyers out-interface-list=WAN \
    place-before=[find log-prefix=FWD-DROP]
# admins only: the first 16 addresses may also reach the switches
add chain=forward action=accept in-interface=wg-lawyers src-address=10.20.200.0/28 \
    dst-address=10.20.99.0/24 protocol=tcp dst-port=22,443 \
    place-before=[find log-prefix=FWD-DROP]
# full tunnel: the laptop's config sets AllowedIPs = 0.0.0.0/0
# trade-off: WireGuard has no per-user RADIUS/MFA; MFA moves to the DMS and the EHR-style apps
# ===== R1-EDGE — RADIUS to NPS · CORE — one more reply line =====
# R1-EDGE + the switches — 802.1X to the Windows NPS (DC01) for desk ports and APs
/radius add service=login,wireless address=10.20.30.10 secret=******** \
    src-address=10.20.99.1
# a fixed source address, so NPS needs one client entry per device (each switch: its own
# 10.20.99.x). The replies need no rule: connection tracking lets them back in
# ===== R1-EDGE — self zone: IKE/ESP in, plus replies to the router's own probes =====
# R1-EDGE — the input chain, for the router itself. WireGuard's rule from the previous block is
# already on top; no IKE or ESP is needed on this version
/ip firewall filter
add chain=input action=accept connection-state=established,related,untracked
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=icmp
add chain=input action=accept in-interface=v99-mgmt
add chain=input action=accept in-interface=wg-lawyers src-address=10.20.200.0/28 comment="admins"
# DHCP: the guests' server, and the relay for everyone else
add chain=input action=accept in-interface-list=!WAN protocol=udp dst-port=67
add chain=input action=drop log=yes log-prefix=IN-DROP
# ===== R1-EDGE — hierarchical shaping + LLQ =====
# R1 (CCR2004) — queue tree replaces the LLQ policy
/ip firewall mangle
add chain=postrouting action=mark-packet new-packet-mark=voice out-interface=ether1 \
    dscp=46 passthrough=no
add chain=postrouting action=mark-packet new-packet-mark=signal out-interface=ether1 \
    dscp=24 passthrough=no
add chain=postrouting action=mark-packet new-packet-mark=rest out-interface=ether1 \
    passthrough=no
/queue type add name=fq kind=fq-codel
/queue tree
add name=WAN-OUT parent=ether1 max-limit=95M
add name=voice parent=WAN-OUT packet-mark=voice priority=1 limit-at=10M max-limit=95M
add name=signal parent=WAN-OUT packet-mark=signal priority=2 limit-at=5M max-limit=95M
add name=rest parent=WAN-OUT packet-mark=rest priority=8 max-limit=95M queue=fq
# ===== All devices — the management baseline =====
# All devices — SSH only from MGMT + the VPN admins, remote syslog, nightly export
/ip service disable telnet,ftp,www,www-ssl,api,api-ssl
/ip service set ssh address=10.20.99.0/24,10.20.200.0/28
/ip service set winbox address=10.20.99.0/24,10.20.200.0/28
/ip ssh set strong-crypto=yes
/user set admin disabled=yes
/user add name=netadmin group=full password=********
/system ntp client set enabled=yes servers=10.20.30.10
/system logging action add name=mon target=remote remote=10.20.99.20
/system logging add topics=info action=mon
/system logging add topics=firewall action=mon
/system scheduler add name=nightly interval=1d start-time=03:00:00 on-event="/export \
    file=nightly"
# neighbour discovery is set in the next block: it differs per device
# ===== All devices — the small print of the baseline =====
# the list the lines below use; created only on devices that don't have it yet
:if ([:len [/interface list find name=MGMT]] = 0) do={
  /interface list add name=MGMT
  /interface list member add list=MGMT interface=v99-mgmt
}
# RouterOS also answers below IP, on every port, until told otherwise
/tool mac-server set allowed-interface-list=MGMT
/tool mac-server mac-winbox set allowed-interface-list=MGMT
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
# CORE and R1 only: on ACC-1/2 the phones learn VLAN 40 from discovery
/ip neighbor discovery-settings set discover-interface-list=MGMT
# this design has no IPv6, so it is off, not merely unfiltered
/ipv6 settings set disable-ipv6=yes
# ACC-1 and ACC-2: only the uplink may announce an IPv6 router (7.22+)
/interface bridge set bridge ra-guard=yes
/interface bridge port set [find interface=bond1] trusted-ra=yes
# R1 only
# a private address with no route here ends here: it never leaves by a WAN
/ip route
add blackhole dst-address=10.0.0.0/8 distance=250
add blackhole dst-address=172.16.0.0/12 distance=250
add blackhole dst-address=192.168.0.0/16 distance=250
# updates: a weekly check that only writes a warning. You install, after
# office hours
/system scheduler add name=update-check start-time=06:00:00 interval=7d on-event={
  /system package update check-for-updates once ; :delay 20s
  :local new [/system package update get latest-version]
  :local now [/system package update get installed-version]
  :if ([:len $new] > 0 && $new != $now) do={ :log warning "RouterOS $new is available" }
}
