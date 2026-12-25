# Build: The Supermarket Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-supermarket.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== ACC-FRONT — C9200L-24P-4G · VLANs and lane ports =====
# ACC-FRONT — CRS328-24P-4S+: one known MAC per lane port, learning off
# enforcement OFF now, ON at the end (lock-out safety)
/system identity set name=ACC-FRONT
/interface bonding add name=uplink slaves=sfp-sfpplus1,sfp-sfpplus2 mode=802.3ad comment="CORE"
/interface bridge add name=bridge vlan-filtering=no
/interface bridge port add bridge=bridge interface=uplink frame-types=admit-only-vlan-tagged
:for i from=1 to=16 do={
/interface bridge port add bridge=bridge interface=("ether" . $i) pvid=10 \
      learn=no \
frame-types=admit-only-untagged-and-priority-tagged comment="lane POS / PIN pad"
}
# lane 3 PIN pad
/interface bridge host add bridge=bridge interface=ether5 mac-address=00:13:C4:00:03:21
# … one static host per lane device and per self-checkout (ether17-20)
/interface bridge port add bridge=bridge interface=ether21 pvid=40 \
    comment="signage"
/interface bridge vlan
add bridge=bridge vlan-ids=10,40 tagged=uplink
add bridge=bridge vlan-ids=99 tagged=bridge,uplink
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.50.99.20/24 interface=v99-mgmt
/ip route add gateway=10.50.99.1
/interface ethernet disable ether22,ether23,ether24
# now safe to enforce VLANs
/interface bridge set bridge vlan-filtering=yes
# a swapped PIN pad just gets no traffic forwarded: silent, not err-disabled (see the appendix)
# ===== ACC-BACK — C9200L-24P-4G =====
# ACC-BACK — CRS326-24G-2S+ : office, scales, ESL, refrigeration, PA
/system identity set name=ACC-BACK
/interface bonding add name=uplink slaves=sfp-sfpplus1,sfp-sfpplus2 mode=802.3ad comment="CORE"
/interface bridge add name=bridge vlan-filtering=yes
/interface bridge port
add bridge=bridge interface=uplink frame-types=admit-only-vlan-tagged
add bridge=bridge interface=ether1 pvid=20 comment="OFFICE (ether1-4)"
add bridge=bridge interface=ether5 pvid=40 comment="deli/bakery/butcher scales (ether5-8)"
add bridge=bridge interface=ether9 pvid=40 comment="ESL base stations, PoE (ether9-14)"
add bridge=bridge interface=ether15 pvid=45 comment="refrigeration controller"
add bridge=bridge interface=ether16 pvid=40 comment="PA / music"
/interface bridge vlan
add bridge=bridge vlan-ids=20,40,45 tagged=uplink
add bridge=bridge vlan-ids=99 tagged=bridge,uplink
# refrigeration: pin its MAC, no learning (= Cisco sticky port-security)
/interface bridge port set [find interface=ether15] learn=no
/interface bridge host add bridge=bridge interface=ether15 mac-address=00:1B:44:00:45:10
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.50.99.21/24 interface=v99-mgmt
/ip route add gateway=10.50.99.1
# ===== SW-CCTV — C9200L-48P-4G =====
# SW-CCTV — CRS354-48P-4S+2Q+ : cameras + NVR, every camera MAC-pinned
/system identity set name=SW-CCTV
/interface bonding add name=uplink slaves=sfp-sfpplus1,sfp-sfpplus2 mode=802.3ad comment="CORE"
/interface bridge add name=bridge vlan-filtering=yes
/interface bridge port
add bridge=bridge interface=uplink frame-types=admit-only-vlan-tagged
add bridge=bridge interface=ether1 pvid=60 comment="camera (ether1-24)"
add bridge=bridge interface=ether48 pvid=60 comment="NVR"
/interface bridge vlan
add bridge=bridge vlan-ids=60 tagged=uplink
add bridge=bridge vlan-ids=99 tagged=bridge,uplink
# cameras: no learning, one static MAC per port (= sticky port-security)
/interface bridge port set [find interface=ether1] learn=no
/interface bridge host add bridge=bridge interface=ether1 mac-address=AC:CC:8E:00:60:01
# … repeat per camera
/interface ethernet disable ether25,ether26,ether27,ether28,ether29,ether30
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.50.99.22/24 interface=v99-mgmt
/ip route add gateway=10.50.99.1
# ===== CORE — C9200-24T · port-channels and SVIs =====
# CORE — CRS326-24S+2Q+, Layer 2 only: LACP to the switches, one trunk to R1 (see the appendix)
/system identity set name=CORE
/interface bonding
add name=bond1 slaves=sfp-sfpplus1,sfp-sfpplus2 mode=802.3ad comment="ACC-FRONT"
add name=bond2 slaves=sfp-sfpplus3,sfp-sfpplus4 mode=802.3ad comment="ACC-BACK"
add name=bond3 slaves=sfp-sfpplus5,sfp-sfpplus6 mode=802.3ad comment="SW-CCTV"
/interface bridge add name=bridge vlan-filtering=no protocol-mode=rstp priority=0x1000
/interface bridge port
add bridge=bridge interface=bond1 frame-types=admit-only-vlan-tagged
add bridge=bridge interface=bond2 frame-types=admit-only-vlan-tagged
add bridge=bridge interface=bond3 frame-types=admit-only-vlan-tagged comment="cameras + mgmt"
add bridge=bridge interface=sfp-sfpplus24 frame-types=admit-only-vlan-tagged comment="R1-EDGE"
/interface bridge vlan
add bridge=bridge vlan-ids=10,20,30,40,45,50 tagged=bond1,bond2,sfp-sfpplus24
add bridge=bridge vlan-ids=60 tagged=bond3,sfp-sfpplus24
add bridge=bridge vlan-ids=99 tagged=bridge,bond1,bond2,bond3,sfp-sfpplus24
/interface vlan add name=v99-mgmt interface=bridge vlan-id=99
/ip address add address=10.50.99.2/24 interface=v99-mgmt
/ip route add gateway=10.50.99.1
/interface bridge set bridge vlan-filtering=yes
# on R1 (CCR2004), port sfp-sfpplus1: one VLAN interface per store VLAN replaces each Cisco SVI
#   /interface vlan add name=v10-cde interface=sfp-sfpplus1 vlan-id=10
#   /ip address add address=10.50.10.1/24 interface=v10-cde
#   … v20-office, v30-handheld, v40-iot, v45-refrig, v60-cctv, v99-mgmt the same way
#   /ip pool add name=p-office ranges=10.50.20.50-10.50.20.250
#   /ip dhcp-server add name=d-office interface=v20-office address-pool=p-office
#   … handheld and store-iot too; the CDE, refrigeration and CCTV stay static
# ===== ACC-FRONT Gi1/0/23-24 and ACC-BACK Gi1/0/21-24 — AP trunks =====
# ACC-FRONT (ether23-24; on ACC-BACK it's ether21-24): AP trunk ports
# APs do local switching: handheld (30) + guest (50) tagged, mgmt (99) untagged
/interface bridge port
add bridge=bridge interface=ether23 pvid=99 comment="AP (local switching)"
add bridge=bridge interface=ether24 pvid=99 comment="AP (local switching)"
/interface bridge vlan add bridge=bridge vlan-ids=30,50 tagged=uplink,ether23,ether24
/interface ethernet enable ether23,ether24
# ===== CORE — SVI ACLs (inbound) =====
# R1 (CCR2004) — routing lives here, so the policy is one stateful chain instead of SVI ACLs
/interface list
add name=HQ comment="the two tunnels join in steps 9 and 10"
add name=MGMT
/interface list member add list=MGMT interface=v99-mgmt
# input = TO the router; forward = THROUGH it; first match wins; end drop = default-deny
/ip firewall filter
add chain=input action=accept connection-state=established,related,untracked
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=icmp
add chain=input action=accept in-interface-list=MGMT
add chain=input action=accept in-interface=!ether1 protocol=udp dst-port=67 comment="DHCP"
add chain=input action=drop log=yes log-prefix=IN-DROP
add chain=forward action=accept connection-state=established,related,untracked
add chain=forward action=drop connection-state=invalid
# step 9 inserts "what HQ may start" here, above the CDE lines
add chain=forward action=accept in-interface=v10-cde out-interface-list=HQ \
    comment="CDE: HQ and nothing else"
add chain=forward action=drop in-interface=v10-cde log=yes log-prefix=CDE-OUT
add chain=forward action=drop out-interface=v10-cde log=yes log-prefix=CDE-IN \
    comment="nothing in the store reaches a till"
add chain=forward action=accept in-interface=v20-office out-interface-list=HQ
add chain=forward action=accept in-interface=v20-office out-interface=v40-iot protocol=tcp \
    dst-port=443
add chain=forward action=accept in-interface=v20-office dst-address=10.50.60.10 \
    protocol=tcp dst-port=443
add chain=forward action=accept in-interface=v30-handheld dst-address=172.16.30.15 \
    protocol=tcp dst-port=443
add chain=forward action=accept in-interface=v40-iot dst-address=172.16.40.0/24
add chain=forward action=accept in-interface=v45-refrig src-address=10.50.45.10 \
    dst-address=172.16.45.20 protocol=tcp dst-port=443
add chain=forward action=accept in-interface=v99-mgmt out-interface-list=HQ protocol=udp \
    dst-port=123,514 comment="time and logs"
add chain=forward action=drop log=yes log-prefix=FWD-DROP
# ===== R1-EDGE — C8200L-1N-4T · LAN side =====
# R1-EDGE — CCR2004: the guest VLAN arrives on the same trunk as the rest (sfp-sfpplus1)
/interface vlan add name=v50-guest interface=sfp-sfpplus1 vlan-id=50
/ip address add address=10.50.50.1/24 interface=v50-guest
/ip pool add name=p-guest ranges=10.50.50.10-10.50.50.250
/ip dhcp-server add name=d-guest interface=v50-guest address-pool=p-guest lease-time=2h
/ip dhcp-server network add address=10.50.50.0/24 gateway=10.50.50.1 \
    dns-server=9.9.9.9,149.112.112.112
# guest total 20 Mb/s both ways
/queue simple add name=guest target=10.50.50.0/24 max-limit=20M/20M
# ===== CORE — uplink to R1 and the guest backstop =====
# CORE has nothing to add: VLAN 50 already reaches R1 on the trunk from step 4. With every VLAN
# routed on R1 there is no transit network, so there is no second path to block either.
# The backstop is step 6's last line: guests have no accept rule towards the store,
# and FWD-DROP logs every attempt. Check it from R1:
/ip firewall filter print stats where log-prefix=FWD-DROP
# ===== R1-EDGE — WAN, NAT and zones =====
# R1-EDGE — fibre, NAT only for office/store-iot/guest, and a default-deny egress
/ip address add address=203.0.113.42/29 interface=ether1 comment="FIBRE"
/ip route add dst-address=0.0.0.0/0 gateway=203.0.113.41
/ip firewall address-list
add list=NAT-SRC address=10.50.20.0/24
add list=NAT-SRC address=10.50.40.0/24
add list=NAT-SRC address=10.50.50.0/24
/ip firewall nat add chain=srcnat action=masquerade out-interface=ether1 \
    src-address-list=NAT-SRC
# these go above step 6's final drop
# office: any out; store-iot: HTTPS only; guest: any out. CDE/handheld/refrig/cctv: never.
/ip firewall filter
add chain=forward action=accept src-address=10.50.20.0/24 out-interface=ether1 \
    place-before=[find log-prefix=FWD-DROP]
add chain=forward action=accept src-address=10.50.40.0/24 out-interface=ether1 \
    protocol=tcp dst-port=443 \
    place-before=[find log-prefix=FWD-DROP]
add chain=forward action=accept src-address=10.50.50.0/24 out-interface=ether1 \
    comment="guest -> internet" \
    place-before=[find log-prefix=FWD-DROP]
add chain=forward action=drop out-interface=ether1 log=yes log-prefix=INET-DROP \
    place-before=[find log-prefix=FWD-DROP]
# ===== R1-EDGE — IKEv2 static VTI to HQ =====
# R1 — RouterOS has no static VTI: chains running MikroTik usually use WireGuard to HQ
/interface wireguard add name=wg-hq1 listen-port=13231
/interface wireguard peers add interface=wg-hq1 comment="HQ head-end 1" \
    public-key="<head-end 1 key>" \
endpoint-address=198.51.100.20 endpoint-port=51820 \
        allowed-address=172.16.0.0/16,10.255.142.0/30 \
    persistent-keepalive=25s
/ip address add address=10.255.142.2/30 interface=wg-hq1
/interface list member add list=HQ interface=wg-hq1
/ip route add dst-address=172.16.0.0/16 gateway=10.255.142.1 check-gateway=ping distance=1 \
    comment="HQ via fibre tunnel"
# IKEv2 + GRE is the alternative if HQ's head-ends must stay IPsec
# ===== R1-EDGE — what may cross the tunnel, in each direction =====
# R1 — store -> HQ was settled in step 6. HQ -> store gets its own short list: a chain that is
# entered before the CDE lines and ends in a drop. HQ is not trusted blindly
/ip firewall filter
add chain=forward action=jump jump-target=hq-in in-interface-list=HQ \
    place-before=[find comment="CDE: HQ and nothing else"]
add chain=hq-in action=accept src-address=172.16.10.0/24 dst-address=10.50.10.0/24 \
    protocol=tcp dst-port=22,443 comment="POS mgmt"
add chain=hq-in action=accept src-address=172.16.40.0/24 dst-address=10.50.40.0/24 \
    protocol=tcp comment="price push to scales/ESL"
add chain=hq-in action=accept src-address=172.16.20.0/24 dst-address=10.50.20.0/24 \
    protocol=tcp dst-port=3389 comment="IT support"
add chain=hq-in action=accept src-address=172.16.60.0/24 dst-address=10.50.60.10 \
    protocol=tcp dst-port=443 comment="security viewing"
add chain=hq-in action=drop log=yes log-prefix=HQ-IN
# ===== R1-EDGE — probe, tracked default, LTE zone, standby tunnel =====
# R1 — second tunnel over LTE, pinned to its own head-end, standby by distance
/ip dhcp-client add interface=ether5 add-default-route=no use-peer-dns=no \
    comment="LTE passthrough"
/ip route add dst-address=198.51.100.21/32 gateway=ether5 comment="head-end 2 only \
    via LTE"
/interface wireguard add name=wg-hq2 listen-port=13232
/interface wireguard peers add interface=wg-hq2 comment="HQ head-end 2" \
    public-key="<head-end 2 key>" \
endpoint-address=198.51.100.21 endpoint-port=51820 \
        allowed-address=172.16.0.0/16,10.255.142.4/30 \
    persistent-keepalive=25s
/ip address add address=10.255.142.6/30 interface=wg-hq2
/interface list member add list=HQ interface=wg-hq2
/ip route add dst-address=172.16.0.0/16 gateway=10.255.142.5 check-gateway=ping distance=2 \
    comment="HQ via LTE tunnel"
# no default route via LTE at all: office and guests simply have no path to it
# ===== R1-EDGE — time-boxed, audited vendor access from HQ's jump host =====
# R1 — the firewall's time matcher does the window
/ip firewall filter add chain=hq-in action=accept src-address=172.16.5.10 \
    dst-address=10.50.45.10 \
    protocol=tcp dst-port=443 time=9h-12h,tue log=yes log-prefix=VENDOR \
    place-before=[find log-prefix=HQ-IN] comment="refrigeration vendor window"
/system logging action add name=hq target=remote remote=172.16.50.5
/system logging add topics=firewall action=hq
# ===== R1-EDGE — classify before encryption, shape the fibre upload =====
# R1 — WireGuard re-encapsulates, so queue the tunnel interface itself
/ip firewall mangle add chain=forward action=mark-packet new-packet-mark=crit \
    out-interface-list=HQ \
    src-address-list=CRITICAL passthrough=no
/ip firewall address-list
add list=CRITICAL address=10.50.10.0/24
add list=CRITICAL address=10.50.30.0/24
/queue tree
add name=hq parent=wg-hq1 max-limit=60M
add name=hq-crit parent=hq packet-mark=crit priority=1 limit-at=20M max-limit=60M
add name=hq-rest parent=hq packet-mark=no-mark priority=8 max-limit=60M
# ===== All devices — time and logging (PCI DSS requirement 10) =====
# All devices — NTP, remote syslog, login auditing (PCI DSS req. 10)
/system clock set time-zone-name=Europe/Athens
/system ntp client set enabled=yes servers=172.16.0.123
/system logging action add name=siem target=remote remote=172.16.50.5 remote-log-format=syslog
/system logging add topics=info action=siem
/system logging add topics=firewall action=siem
/system logging add topics=account action=siem
# keys are hidden from /export by default on RouterOS; keep backups off-box and encrypted
# ===== All devices — management access, rogue DHCP and leaks =====
# the list the lines below use; created only on devices that don't have it yet
:if ([:len [/interface list find name=MGMT]] = 0) do={
  /interface list add name=MGMT
  /interface list member add list=MGMT interface=v99-mgmt
}
# SSH and WinBox only, and only from the management addresses
/ip service disable telnet,ftp,www,api,api-ssl
/ip service set ssh,winbox address=10.50.99.0/24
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
# on ACC-FRONT and ACC-BACK: only the uplink may answer DHCP or announce an IPv6
# router (7.22+)
/interface bridge set bridge dhcp-snooping=yes ra-guard=yes
/interface bridge port set [find interface=uplink] trusted=yes trusted-ra=yes
# on R1 only : with the tunnels down, HQ traffic stops here
/ip route
add blackhole dst-address=10.0.0.0/8 distance=250
add blackhole dst-address=172.16.0.0/12 distance=250
add blackhole dst-address=192.168.0.0/16 distance=250
# updates: a weekly check that only writes a warning. HQ installs: one store,
# a quiet week, then the rest
/system scheduler add name=update-check start-time=06:00:00 interval=7d on-event={
  /system package update check-for-updates once ; :delay 20s
  :local new [/system package update get latest-version]
  :local now [/system package update get installed-version]
  :if ([:len $new] > 0 && $new != $now) do={ :log warning "RouterOS $new is available" }
}
