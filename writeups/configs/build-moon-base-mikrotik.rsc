# Build: The Moon Base Network — full MikroTik RouterOS config
# s-markakis.github.io/writeups/build-moon-base.html  ·  illustrative / lab reference, review before use
# secrets shown as ******** — replace them.

# ===== HAB-1 · step 1 · Alone First =====
/system identity set name=HAB-1
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=lan vlan-filtering=no protocol-mode=rstp
/interface bridge port add bridge=lan interface=ether2 comment="habitat switch"
/interface bridge add name=lo0 protocol-mode=none
/ip address add address=10.77.255.1/32 interface=lo0
/ip address add address=10.77.254.1/30 interface=ether3 comment="to HAB-2"
# ===== HAB-1 · step 2 · Six Zones, Two Gateways =====
/interface vlan
add name=LIFE vlan-id=10 interface=lan comment="life support controllers"
add name=OPS vlan-id=20 interface=lan comment="crew consoles"
add name=SCI vlan-id=30 interface=lan comment="science payloads"
add name=CREW vlan-id=40 interface=lan comment="personal devices"
add name=SUIT vlan-id=50 interface=lan comment="suits and rovers"
add name=SRV vlan-id=60 interface=lan comment="names, time, bundles"
/ip address
add address=10.77.10.2/24 interface=LIFE
add address=10.77.20.2/24 interface=OPS
add address=10.77.30.2/24 interface=SCI
add address=10.77.40.2/24 interface=CREW
add address=10.77.50.2/24 interface=SUIT
add address=10.77.60.2/24 interface=SRV
/interface vrrp
add name=gw-LIFE interface=LIFE vrid=10 priority=200 \
    interval=1s sync-connection-tracking=no
add name=gw-OPS interface=OPS vrid=20 priority=200 \
    interval=1s sync-connection-tracking=no
add name=gw-SCI interface=SCI vrid=30 priority=200 \
    interval=1s sync-connection-tracking=no
add name=gw-CREW interface=CREW vrid=40 priority=200 \
    interval=1s sync-connection-tracking=no
add name=gw-SUIT interface=SUIT vrid=50 priority=200 \
    interval=1s sync-connection-tracking=no
add name=gw-SRV interface=SRV vrid=60 priority=200 \
    interval=1s sync-connection-tracking=no
/ip address
add address=10.77.10.1/32 interface=gw-LIFE
add address=10.77.20.1/32 interface=gw-OPS
add address=10.77.30.1/32 interface=gw-SCI
add address=10.77.40.1/32 interface=gw-CREW
add address=10.77.50.1/32 interface=gw-SUIT
add address=10.77.60.1/32 interface=gw-SRV
/interface bridge port set [find interface=ether2] frame-types=admit-only-vlan-tagged
/interface bridge vlan
add bridge=lan tagged=lan,ether2 vlan-ids=10,20,30,40,50,60
/interface bridge set lan vlan-filtering=yes
# ===== HAB-1 · step 3 · Names and Time Live Here =====
/ip dns set servers="" allow-remote-requests=yes cache-max-ttl=1w
/ip dns static
add name=plc.moon address=10.77.10.20
add name=console.moon address=10.77.20.20
add name=bundles.moon address=10.77.60.10
add name=time.moon address=10.77.60.1
add name=mission.moon address=10.1.0.10 comment="far away, but its name lives here"
/system ntp server set enabled=yes use-local-clock=yes local-clock-stratum=5
/system ntp client set enabled=yes servers=10.77.60.10
# ===== HAB-1 · step 4 · Who May Talk to Life Support =====
/interface list
add name=EARTH
add name=INSIDE
/interface list member
add list=EARTH interface=dte
add list=INSIDE interface=LIFE
add list=INSIDE interface=gw-LIFE
add list=INSIDE interface=OPS
add list=INSIDE interface=gw-OPS
add list=INSIDE interface=SCI
add list=INSIDE interface=gw-SCI
add list=INSIDE interface=CREW
add list=INSIDE interface=gw-CREW
add list=INSIDE interface=SUIT
add list=INSIDE interface=gw-SUIT
add list=INSIDE interface=SRV
add list=INSIDE interface=gw-SRV
/interface list
add name=from-LIFE
add name=from-OPS
add name=from-SCI
add name=from-CREW
add name=from-SUIT
add name=from-SRV
/interface list member
add list=from-LIFE interface=LIFE
add list=from-LIFE interface=gw-LIFE
add list=from-OPS interface=OPS
add list=from-OPS interface=gw-OPS
add list=from-SCI interface=SCI
add list=from-SCI interface=gw-SCI
add list=from-CREW interface=CREW
add list=from-CREW interface=gw-CREW
add list=from-SUIT interface=SUIT
add list=from-SUIT interface=gw-SUIT
add list=from-SRV interface=SRV
add list=from-SRV interface=gw-SRV
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=vrrp in-interface-list=INSIDE
add chain=input action=accept in-interface=ether3 comment="the other habitat router"
add chain=input action=accept protocol=icmp limit=20,40:packet
add chain=input action=accept protocol=udp dst-port=53,123 in-interface-list=INSIDE
add chain=input action=accept protocol=tcp dst-port=53 in-interface-list=INSIDE
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=from-OPS
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept connection-state=established,related comment="inside"
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=from-OPS out-interface=LIFE protocol=tcp \
    dst-port=502 \
    comment="consoles read and command life support"
add chain=forward action=accept in-interface-list=from-OPS out-interface=SUIT protocol=tcp \
    dst-port=5061
add chain=forward action=accept in-interface-list=from-SUIT out-interface=OPS protocol=tcp \
    dst-port=8443
add chain=forward action=accept in-interface-list=INSIDE out-interface=SRV protocol=tcp \
    dst-port=4556 \
    comment="everybody may hand a bundle to the bundle node"
add chain=forward action=drop comment="everything else between zones"
# ===== HAB-1 · step 5 · Two Roads to Earth =====
/ip address add address=10.77.253.1/30 interface=dte comment="direct link"
/interface wireguard add name=wg-direct listen-port=51820 mtu=1420
/ip address add address=10.77.252.1/30 interface=wg-direct
/ip route add dst-address=10.200.1.0/30 gateway=10.77.253.2 comment="tunnel end on Earth"
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=wg-direct public-key="<mcc_direct-pub>" \
    endpoint-address=10.200.1.2 endpoint-port=51820 \
    allowed-address=0.0.0.0/0 persistent-keepalive=25s
/interface list member add list=EARTH interface=wg-direct
/ip firewall filter add chain=input action=accept protocol=udp dst-port=51820 \
    in-interface=dte src-address=10.200.1.2 \
    place-before=[find comment="everything else to the router"]
# ===== HAB-1 · step 6 · Routing That Doesn't Mind Waiting =====
/routing ospf instance add name=moon router-id=10.77.255.1
/routing ospf area add name=bb instance=moon area-id=0.0.0.0
/routing ospf interface-template
add area=bb interfaces=lo0 passive
add area=bb networks=10.77.0.0/18 passive
add area=bb interfaces=ether3 type=ptp cost=1 auth=sha256 auth-id=1 auth-key="********"
add area=bb interfaces=wg-direct type=ptp cost=10 hello-interval=10s dead-interval=40s \
    retransmit-interval=8s auth=sha256 auth-id=1 auth-key="********"
/ip firewall filter
add chain=input action=accept protocol=ospf in-interface=wg-direct \
    place-before=[find comment="everything else to the router"]
add chain=forward action=jump jump-target=earth src-address=10.1.0.0/24 \
    place-before=[find comment="inside"]
add chain=forward action=jump jump-target=earth dst-address=10.1.0.0/24 \
    place-before=[find comment="inside"]
add chain=earth action=drop dst-address=10.1.0.0/24 in-interface-list=EARTH \
    comment="Earth talking to Earth through us"
add chain=earth action=drop src-address=10.1.0.0/24 in-interface-list=INSIDE \
    comment="a forged Earth address"
add chain=earth action=accept protocol=tcp port=4556 src-address=10.77.60.10 \
    dst-address=10.1.0.10 comment="bundles down"
add chain=earth action=accept protocol=tcp port=4556 src-address=10.1.0.10 \
    dst-address=10.77.60.10 comment="bundles up"
add chain=earth action=accept protocol=udp port=5004 src-address=10.77.20.0/24 \
    dst-address=10.1.0.10 comment="voice down"
add chain=earth action=accept protocol=udp port=5004 src-address=10.1.0.10 \
    dst-address=10.77.20.0/24 comment="voice up"
add chain=earth action=drop
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.1.0.10 \
    in-interface-list=EARTH \
    place-before=[find comment="everything else to the router"]
# ===== HAB-1 · step 7 · A Full Pipe and a Human Voice =====
/queue type add name=fq-moon kind=fq-codel fq-codel-interval=3s fq-codel-target=150ms
/ip firewall mangle
add chain=forward action=mark-packet new-packet-mark=voice passthrough=no protocol=udp \
    port=5004 out-interface=wg-direct
add chain=forward action=mark-packet new-packet-mark=bundle passthrough=no protocol=tcp \
    port=4556 out-interface=wg-direct
add chain=output action=mark-packet new-packet-mark=control passthrough=no protocol=ospf \
    out-interface=wg-direct
/queue tree
add name=down parent=wg-direct max-limit=20M
add name=down-control parent=down packet-mark=control priority=1 limit-at=1M max-limit=20M
add name=down-voice parent=down packet-mark=voice priority=2 limit-at=2M max-limit=20M
add name=down-bundle parent=down packet-mark=bundle priority=7 limit-at=5M max-limit=20M \
    queue=fq-moon
add name=down-rest parent=down packet-mark=no-mark priority=8 limit-at=1M max-limit=20M \
    queue=fq-moon
# ===== HAB-1 · step 8 · Changes That Undo Themselves =====
/system script
add name=guard policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  :if ([:len [/system scheduler find name=undo]] > 0) do={ :error "already armed" }
  /routing export show-sensitive file=guard-routing
  /system scheduler remove [find name=mend]
  /system scheduler add name=mend start-time=startup on-event="/system script run mend" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  /system backup save name=guard dont-encrypt=yes
  :delay 60s
  :global undoAt ([/system resource get uptime] + 10m)
  /system scheduler add name=undo interval=10s start-time=startup \
      on-event="/system script run undo" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  :log warning "guard armed: this router goes back in 10 minutes unless somebody runs keep"
}
add name=undo policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # after a restart nobody remembers the deadline: then it is time
  :global undoAt
  :local late true
  :if ([:typeof $undoAt] = "time") do={ :set late ([/system resource get uptime] >= \
      $undoAt) }
  :if ($late) do={ /system backup load name=guard.backup password="" }
}
add name=mend policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # runs once after an undo: the first restore on a new router brings back everything
  # except /routing
  :delay 15s
  :if ([:len [/routing ospf interface-template find]] = 0) do={
    /import guard-routing.rsc
    :log warning "undone, and routing put back by hand"
  }
  /system scheduler remove [find name=mend]
  /file remove [find name~"^guard"]
}
add name=keep policy=read,write,policy,test,ftp source={
  /system scheduler remove [find name~"^(undo|mend)\$"]
  /file remove [find name~"^guard"]
  :log warning "change kept"
}
# ===== HAB-1 · step 10 · Noticing, and Doing Nothing =====
/system logging action set memory memory-lines=10000
/tool netwatch add name=earth-direct type=icmp host=10.77.252.2 interval=30s timeout=5s \
    packet-count=3 packet-interval=1s thr-max=6s thr-avg=6s thr-stdev=2s thr-jitter=6s \
    thr-loss-percent=70 start-delay=30s \
    down-script=":log warning \"Earth lost on the direct path\"" \
    up-script=":log warning \"Earth back on the direct path\""
# ===== HAB-2 · step 1 · Alone First =====
/system identity set name=HAB-2
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/interface bridge add name=lan vlan-filtering=no protocol-mode=rstp
/interface bridge port add bridge=lan interface=ether2 comment="habitat switch"
/interface bridge add name=lo0 protocol-mode=none
/ip address add address=10.77.255.2/32 interface=lo0
/ip address add address=10.77.254.2/30 interface=ether3 comment="to HAB-1"
# ===== HAB-2 · step 2 · Six Zones, Two Gateways =====
/interface vlan
add name=LIFE vlan-id=10 interface=lan comment="life support controllers"
add name=OPS vlan-id=20 interface=lan comment="crew consoles"
add name=SCI vlan-id=30 interface=lan comment="science payloads"
add name=CREW vlan-id=40 interface=lan comment="personal devices"
add name=SUIT vlan-id=50 interface=lan comment="suits and rovers"
add name=SRV vlan-id=60 interface=lan comment="names, time, bundles"
/ip address
add address=10.77.10.3/24 interface=LIFE
add address=10.77.20.3/24 interface=OPS
add address=10.77.30.3/24 interface=SCI
add address=10.77.40.3/24 interface=CREW
add address=10.77.50.3/24 interface=SUIT
add address=10.77.60.3/24 interface=SRV
/interface vrrp
add name=gw-LIFE interface=LIFE vrid=10 priority=100 \
    interval=1s sync-connection-tracking=no
add name=gw-OPS interface=OPS vrid=20 priority=100 \
    interval=1s sync-connection-tracking=no
add name=gw-SCI interface=SCI vrid=30 priority=100 \
    interval=1s sync-connection-tracking=no
add name=gw-CREW interface=CREW vrid=40 priority=100 \
    interval=1s sync-connection-tracking=no
add name=gw-SUIT interface=SUIT vrid=50 priority=100 \
    interval=1s sync-connection-tracking=no
add name=gw-SRV interface=SRV vrid=60 priority=100 \
    interval=1s sync-connection-tracking=no
/ip address
add address=10.77.10.1/32 interface=gw-LIFE
add address=10.77.20.1/32 interface=gw-OPS
add address=10.77.30.1/32 interface=gw-SCI
add address=10.77.40.1/32 interface=gw-CREW
add address=10.77.50.1/32 interface=gw-SUIT
add address=10.77.60.1/32 interface=gw-SRV
/interface bridge port set [find interface=ether2] frame-types=admit-only-vlan-tagged
/interface bridge vlan
add bridge=lan tagged=lan,ether2 vlan-ids=10,20,30,40,50,60
/interface bridge set lan vlan-filtering=yes
# ===== HAB-2 · step 3 · Names and Time Live Here =====
/ip dns set servers="" allow-remote-requests=yes cache-max-ttl=1w
/ip dns static
add name=plc.moon address=10.77.10.20
add name=console.moon address=10.77.20.20
add name=bundles.moon address=10.77.60.10
add name=time.moon address=10.77.60.1
add name=mission.moon address=10.1.0.10 comment="far away, but its name lives here"
/system ntp server set enabled=yes use-local-clock=yes local-clock-stratum=6
/system ntp client set enabled=yes servers=10.77.254.1
# ===== HAB-2 · step 4 · Who May Talk to Life Support =====
/interface list
add name=EARTH
add name=INSIDE
/interface list member
add list=EARTH interface=rly
add list=INSIDE interface=LIFE
add list=INSIDE interface=gw-LIFE
add list=INSIDE interface=OPS
add list=INSIDE interface=gw-OPS
add list=INSIDE interface=SCI
add list=INSIDE interface=gw-SCI
add list=INSIDE interface=CREW
add list=INSIDE interface=gw-CREW
add list=INSIDE interface=SUIT
add list=INSIDE interface=gw-SUIT
add list=INSIDE interface=SRV
add list=INSIDE interface=gw-SRV
/interface list
add name=from-LIFE
add name=from-OPS
add name=from-SCI
add name=from-CREW
add name=from-SUIT
add name=from-SRV
/interface list member
add list=from-LIFE interface=LIFE
add list=from-LIFE interface=gw-LIFE
add list=from-OPS interface=OPS
add list=from-OPS interface=gw-OPS
add list=from-SCI interface=SCI
add list=from-SCI interface=gw-SCI
add list=from-CREW interface=CREW
add list=from-CREW interface=gw-CREW
add list=from-SUIT interface=SUIT
add list=from-SUIT interface=gw-SUIT
add list=from-SRV interface=SRV
add list=from-SRV interface=gw-SRV
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=vrrp in-interface-list=INSIDE
add chain=input action=accept in-interface=ether3 comment="the other habitat router"
add chain=input action=accept protocol=icmp limit=20,40:packet
add chain=input action=accept protocol=udp dst-port=53,123 in-interface-list=INSIDE
add chain=input action=accept protocol=tcp dst-port=53 in-interface-list=INSIDE
add chain=input action=accept protocol=tcp dst-port=22 in-interface-list=from-OPS
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept connection-state=established,related comment="inside"
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=from-OPS out-interface=LIFE protocol=tcp \
    dst-port=502 \
    comment="consoles read and command life support"
add chain=forward action=accept in-interface-list=from-OPS out-interface=SUIT protocol=tcp \
    dst-port=5061
add chain=forward action=accept in-interface-list=from-SUIT out-interface=OPS protocol=tcp \
    dst-port=8443
add chain=forward action=accept in-interface-list=INSIDE out-interface=SRV protocol=tcp \
    dst-port=4556 \
    comment="everybody may hand a bundle to the bundle node"
add chain=forward action=drop comment="everything else between zones"
# ===== HAB-2 · step 5 · Two Roads to Earth =====
/ip address add address=10.77.253.5/30 interface=rly comment="relay link"
/interface wireguard add name=wg-relay listen-port=51820 mtu=1420
/ip address add address=10.77.252.5/30 interface=wg-relay
/ip route add dst-address=10.200.2.0/30 gateway=10.77.253.6 comment="tunnel end on Earth"
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=wg-relay public-key="<mcc_relay-pub>" \
    endpoint-address=10.200.2.2 endpoint-port=51821 \
    allowed-address=0.0.0.0/0 persistent-keepalive=25s
/interface list member add list=EARTH interface=wg-relay
/ip firewall filter add chain=input action=accept protocol=udp dst-port=51820 \
    in-interface=rly src-address=10.200.2.2 \
    place-before=[find comment="everything else to the router"]
# ===== HAB-2 · step 6 · Routing That Doesn't Mind Waiting =====
/routing ospf instance add name=moon router-id=10.77.255.2
/routing ospf area add name=bb instance=moon area-id=0.0.0.0
/routing ospf interface-template
add area=bb interfaces=lo0 passive
add area=bb networks=10.77.0.0/18 passive
add area=bb interfaces=ether3 type=ptp cost=1 auth=sha256 auth-id=1 auth-key="********"
add area=bb interfaces=wg-relay type=ptp cost=20 hello-interval=10s dead-interval=40s \
    retransmit-interval=8s auth=sha256 auth-id=1 auth-key="********"
/ip firewall filter
add chain=input action=accept protocol=ospf in-interface=wg-relay \
    place-before=[find comment="everything else to the router"]
add chain=forward action=jump jump-target=earth src-address=10.1.0.0/24 \
    place-before=[find comment="inside"]
add chain=forward action=jump jump-target=earth dst-address=10.1.0.0/24 \
    place-before=[find comment="inside"]
add chain=earth action=drop dst-address=10.1.0.0/24 in-interface-list=EARTH \
    comment="Earth talking to Earth through us"
add chain=earth action=drop src-address=10.1.0.0/24 in-interface-list=INSIDE \
    comment="a forged Earth address"
add chain=earth action=accept protocol=tcp port=4556 src-address=10.77.60.10 \
    dst-address=10.1.0.10 comment="bundles down"
add chain=earth action=accept protocol=tcp port=4556 src-address=10.1.0.10 \
    dst-address=10.77.60.10 comment="bundles up"
add chain=earth action=accept protocol=udp port=5004 src-address=10.77.20.0/24 \
    dst-address=10.1.0.10 comment="voice down"
add chain=earth action=accept protocol=udp port=5004 src-address=10.1.0.10 \
    dst-address=10.77.20.0/24 comment="voice up"
add chain=earth action=drop
add chain=input action=accept protocol=tcp dst-port=22 src-address=10.1.0.10 \
    in-interface-list=EARTH \
    place-before=[find comment="everything else to the router"]
# ===== HAB-2 · step 7 · A Full Pipe and a Human Voice =====
/queue type add name=fq-moon kind=fq-codel fq-codel-interval=3s fq-codel-target=150ms
/ip firewall mangle
add chain=forward action=mark-packet new-packet-mark=voice passthrough=no protocol=udp \
    port=5004 out-interface=wg-relay
add chain=forward action=mark-packet new-packet-mark=bundle passthrough=no protocol=tcp \
    port=4556 out-interface=wg-relay
add chain=output action=mark-packet new-packet-mark=control passthrough=no protocol=ospf \
    out-interface=wg-relay
/queue tree
add name=down parent=wg-relay max-limit=20M
add name=down-control parent=down packet-mark=control priority=1 limit-at=1M max-limit=20M
add name=down-voice parent=down packet-mark=voice priority=2 limit-at=2M max-limit=20M
add name=down-bundle parent=down packet-mark=bundle priority=7 limit-at=5M max-limit=20M \
    queue=fq-moon
add name=down-rest parent=down packet-mark=no-mark priority=8 limit-at=1M max-limit=20M \
    queue=fq-moon
# ===== HAB-2 · step 8 · Changes That Undo Themselves =====
/system script
add name=guard policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  :if ([:len [/system scheduler find name=undo]] > 0) do={ :error "already armed" }
  /routing export show-sensitive file=guard-routing
  /system scheduler remove [find name=mend]
  /system scheduler add name=mend start-time=startup on-event="/system script run mend" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  /system backup save name=guard dont-encrypt=yes
  :delay 60s
  :global undoAt ([/system resource get uptime] + 10m)
  /system scheduler add name=undo interval=10s start-time=startup \
      on-event="/system script run undo" \
    policy=read,write,policy,test,reboot,ftp,password,sensitive
  :log warning "guard armed: this router goes back in 10 minutes unless somebody runs keep"
}
add name=undo policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # after a restart nobody remembers the deadline: then it is time
  :global undoAt
  :local late true
  :if ([:typeof $undoAt] = "time") do={ :set late ([/system resource get uptime] >= \
      $undoAt) }
  :if ($late) do={ /system backup load name=guard.backup password="" }
}
add name=mend policy=read,write,policy,test,reboot,ftp,password,sensitive source={
  # runs once after an undo: the first restore on a new router brings back everything
  # except /routing
  :delay 15s
  :if ([:len [/routing ospf interface-template find]] = 0) do={
    /import guard-routing.rsc
    :log warning "undone, and routing put back by hand"
  }
  /system scheduler remove [find name=mend]
  /file remove [find name~"^guard"]
}
add name=keep policy=read,write,policy,test,ftp source={
  /system scheduler remove [find name~"^(undo|mend)\$"]
  /file remove [find name~"^guard"]
  :log warning "change kept"
}
# ===== HAB-2 · step 10 · Noticing, and Doing Nothing =====
/system logging action set memory memory-lines=10000
/tool netwatch add name=earth-relay type=icmp host=10.77.252.6 interval=30s timeout=5s \
    packet-count=3 packet-interval=1s thr-max=6s thr-avg=6s thr-stdev=2s thr-jitter=6s \
    thr-loss-percent=70 start-delay=30s \
    down-script=":log warning \"Earth lost on the relay path\"" \
    up-script=":log warning \"Earth back on the relay path\""
# ===== GS-DIRECT · step 1 · Alone First =====
/system identity set name=GS-DIRECT
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip address
add address=10.77.253.2/30 interface=moon
add address=10.200.1.1/30 interface=wan
/ip firewall filter
add chain=input action=accept protocol=icmp limit=20,40:packet
add chain=input action=accept protocol=tcp dst-port=22 in-interface=wan \
    src-address=10.1.0.10
add chain=input action=accept connection-state=established,related
add chain=input action=drop
add chain=forward action=accept protocol=udp dst-port=51820,51821 \
    comment="the encrypted tunnel, either way"
add chain=forward action=drop comment="a dish has nothing else to say"
# ===== GS-RELAY · step 1 · Alone First =====
/system identity set name=GS-RELAY
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip address
add address=10.77.253.6/30 interface=moon
add address=10.200.2.1/30 interface=wan
/ip firewall filter
add chain=input action=accept protocol=icmp limit=20,40:packet
add chain=input action=accept protocol=tcp dst-port=22 in-interface=wan \
    src-address=10.1.0.10
add chain=input action=accept connection-state=established,related
add chain=input action=drop
add chain=forward action=accept protocol=udp dst-port=51820,51821 \
    comment="the encrypted tunnel, either way"
add chain=forward action=drop comment="a dish has nothing else to say"
# ===== MCC · step 1 · Alone First =====
/system identity set name=MCC
/system clock set time-zone-name=UTC
/ip service disable telnet,ftp,www,api,api-ssl,winbox
/ip ssh set strong-crypto=yes
/tool mac-server set allowed-interface-list=none
/tool mac-server mac-winbox set allowed-interface-list=none
/tool mac-server ping set enabled=no
/tool bandwidth-server set enabled=no
/ip neighbor discovery-settings set discover-interface-list=none
/ipv6 settings set disable-ipv6=yes
/ip address
add address=10.200.1.2/30 interface=gs1
add address=10.200.2.2/30 interface=gs2
add address=10.1.0.1/24 interface=lan
/ip route
add dst-address=10.77.253.0/30 gateway=10.200.1.1
add dst-address=10.77.253.4/30 gateway=10.200.2.1
# ===== MCC · step 5 · Two Roads to Earth =====
/interface wireguard add name=wg-direct listen-port=51820 mtu=1420
/ip address add address=10.77.252.2/30 interface=wg-direct
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=wg-direct public-key="<h1_direct-pub>" \
    endpoint-address=10.77.253.1 endpoint-port=51820 allowed-address=0.0.0.0/0 \
    responder=yes comment="the Moon starts, Earth answers"
/interface wireguard add name=wg-relay listen-port=51821 mtu=1420
/ip address add address=10.77.252.6/30 interface=wg-relay
# --- wait a few seconds, then: ---
/interface wireguard peers add interface=wg-relay public-key="<h2_relay-pub>" \
    endpoint-address=10.77.253.5 endpoint-port=51820 allowed-address=0.0.0.0/0 \
    responder=yes comment="the Moon starts, Earth answers"
/ip firewall filter
add chain=input action=accept connection-state=established,related
add chain=input action=accept protocol=udp dst-port=51820,51821
add chain=input action=accept protocol=icmp limit=20,40:packet
add chain=input action=accept protocol=tcp dst-port=22 in-interface=lan \
    src-address=10.1.0.10
add chain=input action=drop comment="everything else to the router"
add chain=forward action=accept protocol=tcp port=4556 src-address=10.1.0.10 \
    dst-address=10.77.60.10
add chain=forward action=accept protocol=tcp port=4556 src-address=10.77.60.10 \
    dst-address=10.1.0.10
add chain=forward action=accept protocol=udp port=5004 src-address=10.1.0.10 \
    dst-address=10.77.20.0/24
add chain=forward action=accept protocol=udp port=5004 src-address=10.77.20.0/24 \
    dst-address=10.1.0.10
add chain=forward action=accept protocol=tcp port=22 src-address=10.1.0.10 \
    dst-address=10.77.255.0/24
add chain=forward action=accept protocol=tcp port=22 src-address=10.77.255.0/24 \
    dst-address=10.1.0.10
add chain=forward action=drop
# ===== MCC · step 6 · Routing That Doesn't Mind Waiting =====
/routing ospf instance add name=moon router-id=10.1.0.1
/routing ospf area add name=bb instance=moon area-id=0.0.0.0
/routing ospf interface-template
add area=bb interfaces=lan passive
add area=bb interfaces=wg-direct type=ptp cost=10 hello-interval=10s dead-interval=40s \
    retransmit-interval=8s auth=sha256 auth-id=1 auth-key="********"
add area=bb interfaces=wg-relay type=ptp cost=20 hello-interval=10s dead-interval=40s \
    retransmit-interval=8s auth=sha256 auth-id=1 auth-key="********"
/ip firewall filter
add chain=input action=accept protocol=ospf in-interface=wg-direct \
    place-before=[find comment="everything else to the router"]
add chain=input action=accept protocol=ospf in-interface=wg-relay \
    place-before=[find comment="everything else to the router"]
